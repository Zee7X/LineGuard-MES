import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/lineguard_api.dart';
import '../../core/api/models.dart';
import '../../core/realtime/live_data.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/esign_dialog.dart';
import '../../ui/widgets/password_field.dart';

final usersProvider = FutureProvider.autoDispose<List<UserAccount>>((ref) => ref.read(apiProvider).users());

/// Admin: user & role management, machine thresholds (signed master-data change).
class AdminPage extends ConsumerWidget {
  const AdminPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => const DefaultTabController(
    length: 2,
    child: Column(
      children: [
        TabBar(
          tabs: [
            Tab(text: 'Users & roles'),
            Tab(text: 'Machine thresholds'),
          ],
        ),
        Expanded(child: TabBarView(children: [_UsersTab(), _MachinesTab()])),
      ],
    ),
  );
}

class _UsersTab extends ConsumerWidget {
  const _UsersTab();

  Future<void> _edit(BuildContext context, WidgetRef ref, [UserAccount? user]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _UserDialog(user: user),
    );
    if (saved == true) ref.invalidate(usersProvider);
  }

  Future<void> _resetPassword(BuildContext context, WidgetRef ref, UserAccount u) async {
    final ctrl = TextEditingController();
    final key = GlobalKey<FormState>();
    final pw = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Reset password — ${u.employeeId}'),
        content: Form(
          key: key,
          child: PasswordField(controller: ctrl, label: 'New password', autofocus: true, validator: _passwordRule),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (key.currentState!.validate()) Navigator.pop(ctx, ctrl.text);
            },
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (pw == null) return;
    try {
      await ref.read(apiProvider).resetPassword(u.id, pw);
      if (context.mounted) showOk(context, 'Password reset; all sessions of ${u.employeeId} were revoked');
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final users = ref.watch(usersProvider);
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        SectionTitle(
          'Users',
          trailing: FilledButton.icon(
            onPressed: () => _edit(context, ref),
            icon: const Icon(Icons.person_add),
            label: const Text('Add user'),
          ),
        ),
        AsyncBody(
          value: users,
          onRetry: () => ref.invalidate(usersProvider),
          builder: (list) => Column(
            children: [
              for (final u in list)
                Card(
                  child: ListTile(
                    leading: Icon(Icons.person, color: u.isActive ? null : Colors.grey),
                    title: Text('${u.employeeId} · ${u.fullName}'),
                    subtitle: Text(
                      '${u.role.label}${u.isActive ? '' : ' · INACTIVE'}${u.lockoutEndUtc != null && u.lockoutEndUtc!.isAfter(DateTime.now().toUtc()) ? ' · LOCKED until ${fmtTime(u.lockoutEndUtc)}' : ''}',
                    ),
                    trailing: MediaQuery.sizeOf(context).width < 600
                        // Phones: one menu instead of three icons so the name keeps its width.
                        ? PopupMenuButton<String>(
                            tooltip: 'Actions',
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            color: LgColors.surface,
                            onSelected: (v) async {
                              if (v == 'edit') _edit(context, ref, u);
                              if (v == 'reset') _resetPassword(context, ref, u);
                              if (v == 'unlock') {
                                try {
                                  await ref.read(apiProvider).unlockUser(u.id);
                                  ref.invalidate(usersProvider);
                                } catch (e) {
                                  if (context.mounted) showError(context, e);
                                }
                              }
                            },
                            itemBuilder: (_) => [
                              const PopupMenuItem(value: 'edit', child: Text('Edit')),
                              const PopupMenuItem(value: 'reset', child: Text('Reset password')),
                              if (u.lockoutEndUtc != null) const PopupMenuItem(value: 'unlock', child: Text('Unlock')),
                            ],
                          )
                        : Wrap(
                            children: [
                              if (u.lockoutEndUtc != null)
                                IconButton(
                                  tooltip: 'Unlock',
                                  icon: const Icon(Icons.lock_open),
                                  onPressed: () async {
                                    try {
                                      await ref.read(apiProvider).unlockUser(u.id);
                                      ref.invalidate(usersProvider);
                                    } catch (e) {
                                      if (context.mounted) showError(context, e);
                                    }
                                  },
                                ),
                              IconButton(
                                tooltip: 'Reset password',
                                icon: const Icon(Icons.password),
                                onPressed: () => _resetPassword(context, ref, u),
                              ),
                              IconButton(tooltip: 'Edit', icon: const Icon(Icons.edit), onPressed: () => _edit(context, ref, u)),
                            ],
                          ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

String? _passwordRule(String? v) {
  if (v == null || v.length < 10) return 'At least 10 characters';
  if (!RegExp('[A-Za-z]').hasMatch(v) || !RegExp('[0-9]').hasMatch(v)) return 'Must contain letters and digits';
  return null;
}

class _UserDialog extends ConsumerStatefulWidget {
  const _UserDialog({this.user});
  final UserAccount? user;

  @override
  ConsumerState<_UserDialog> createState() => _UserDialogState();
}

class _UserDialogState extends ConsumerState<_UserDialog> {
  final _key = GlobalKey<FormState>();
  late final _employee = TextEditingController(text: widget.user?.employeeId ?? '');
  late final _name = TextEditingController(text: widget.user?.fullName ?? '');
  final _password = TextEditingController();
  late UserRole _role = widget.user?.role ?? UserRole.Operator;
  late bool _active = widget.user?.isActive ?? true;

  @override
  void dispose() {
    _employee.dispose();
    _name.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_key.currentState!.validate()) return;
    final api = ref.read(apiProvider);
    try {
      if (widget.user == null) {
        await api.createUser(_employee.text.trim(), _name.text.trim(), _password.text, _role);
      } else {
        await api.updateUser(widget.user!.id, _name.text.trim(), _role, _active);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.user == null;
    return AlertDialog(
      title: Text(isNew ? 'Add user' : 'Edit ${widget.user!.employeeId}'),
      content: SizedBox(
        width: 400,
        child: Form(
          key: _key,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _employee,
                enabled: isNew,
                decoration: const InputDecoration(labelText: 'Employee ID'),
                validator: (v) => RegExp(r'^[A-Za-z0-9._-]{1,32}$').hasMatch(v ?? '') ? null : 'Letters, digits, . _ - (max 32)',
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Full name'),
                validator: (v) => (v ?? '').trim().isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<UserRole>(
                isExpanded: true,
                initialValue: _role,
                decoration: const InputDecoration(labelText: 'Role'),
                items: [for (final r in UserRole.values) DropdownMenuItem(value: r, child: Text(r.label))],
                onChanged: (v) => setState(() => _role = v!),
              ),
              if (isNew) ...[
                const SizedBox(height: 12),
                PasswordField(controller: _password, label: 'Initial password', validator: _passwordRule),
              ] else
                SwitchListTile(value: _active, onChanged: (v) => setState(() => _active = v), title: const Text('Active')),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}

class _MachinesTab extends ConsumerWidget {
  const _MachinesTab();

  Future<void> _edit(BuildContext context, WidgetRef ref, Machine m) async {
    final values = await showDialog<(double, double, double)>(
      context: context,
      builder: (_) => _ThresholdDialog(machine: m),
    );
    if (values == null || !context.mounted) return;
    final sig = await showSignatureDialog(
      context,
      purpose: SignaturePurpose.MASTER_DATA_CHANGE,
      meaning: 'Change safety thresholds of ${m.code}',
    );
    if (sig == null) return;
    try {
      await ref.read(apiProvider).updateThresholds(m, values.$1, values.$2, values.$3, sig.token);
      ref.invalidate(machinesProvider);
      if (context.mounted) showOk(context, '${m.code} thresholds updated');
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final machines = ref.watch(machinesProvider);
    return AsyncBody(
      value: machines,
      builder: (list) => ListView(
        padding: EdgeInsets.zero,
        children: [
          for (final o in list)
            ActionTile(
              leading: Icon(Icons.precision_manufacturing, color: LgColors.forState(o.machine.status)),
              title: Text('${o.machine.code} · ${o.machine.name}'),
              subtitle: Text(
                'Max ${o.machine.maxTempC} °C · max ${o.machine.maxPressureBar} bar · ideal cycle ${o.machine.idealCycleTimeSec.toStringAsFixed(0)} s',
              ),
              actions: [FilledButton.tonal(onPressed: () => _edit(context, ref, o.machine), child: const Text('Edit (e-sign)'))],
            ),
        ],
      ),
    );
  }
}

class _ThresholdDialog extends StatefulWidget {
  const _ThresholdDialog({required this.machine});
  final Machine machine;

  @override
  State<_ThresholdDialog> createState() => _ThresholdDialogState();
}

class _ThresholdDialogState extends State<_ThresholdDialog> {
  final _key = GlobalKey<FormState>();
  late final _temp = TextEditingController(text: widget.machine.maxTempC.toString());
  late final _pressure = TextEditingController(text: widget.machine.maxPressureBar.toString());
  late final _cycle = TextEditingController(text: widget.machine.idealCycleTimeSec.toString());

  @override
  void dispose() {
    _temp.dispose();
    _pressure.dispose();
    _cycle.dispose();
    super.dispose();
  }

  String? _num(String? v, double min, double max) {
    final d = double.tryParse(v ?? '');
    return (d == null || d <= min || d > max) ? 'Between $min and $max' : null;
  }

  @override
  Widget build(BuildContext context) {
    final f = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.\-]'))];
    return AlertDialog(
      title: Text('Thresholds — ${widget.machine.code}'),
      content: Form(
        key: _key,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _temp,
              inputFormatters: f,
              decoration: const InputDecoration(labelText: 'Max temperature (°C)'),
              validator: (v) => _num(v, -50, 1500),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _pressure,
              inputFormatters: f,
              decoration: const InputDecoration(labelText: 'Max pressure (bar)'),
              validator: (v) => _num(v, 0, 1000),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _cycle,
              inputFormatters: f,
              decoration: const InputDecoration(labelText: 'Ideal cycle time (s)'),
              validator: (v) => _num(v, 0, 86400),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: () {
            if (_key.currentState!.validate()) {
              Navigator.pop(context, (double.parse(_temp.text), double.parse(_pressure.text), double.parse(_cycle.text)));
            }
          },
          child: const Text('Continue to signature'),
        ),
      ],
    );
  }
}
