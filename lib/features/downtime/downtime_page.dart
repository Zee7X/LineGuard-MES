import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/models.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/realtime/live_data.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/common.dart';

/// FR-5.1/5.2: auto-opened downtime tickets; a root cause is mandatory before the machine can run again.
class DowntimePage extends ConsumerStatefulWidget {
  const DowntimePage({super.key});

  @override
  ConsumerState<DowntimePage> createState() => _DowntimePageState();
}

class _DowntimePageState extends ConsumerState<DowntimePage> {
  late final Timer _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {})); // live durations
  }

  @override
  void dispose() {
    _ticker.cancel();
    super.dispose();
  }

  Future<void> _resolve(Downtime d) async {
    final result = await showDialog<(DowntimeReason, String)>(context: context, builder: (_) => _ResolveDialog(downtime: d));
    if (result == null) return;
    try {
      await ref.read(downtimeProvider.notifier).resolve(d.id, result.$1, result.$2);
      if (mounted) showOk(context, '${d.machineCode} released back to RUNNING');
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(downtimeProvider);
    final canResolve = ref.watch(permissionsProvider).productionFloor;
    final now = DateTime.now().toUtc();

    return AsyncBody(
      value: value,
      onRetry: () => ref.invalidate(downtimeProvider),
      builder: (list) {
        final open = list.where((d) => d.isOpen).toList();
        final closed = list.where((d) => !d.isOpen).toList();
        return ListView(padding: const EdgeInsets.all(8), children: [
          SectionTitle('Open downtime (${open.length})'),
          if (open.isEmpty) const Card(child: ListTile(leading: Icon(Icons.check_circle, color: LgColors.running), title: Text('All machines available'))),
          for (final d in open)
            Card(
              color: LgColors.fault.withValues(alpha: 0.15),
              child: ListTile(
                leading: const Icon(Icons.timer, color: LgColors.fault),
                title: Text('${d.machineCode} · ${d.triggerState.name}'),
                subtitle: Text('Since ${fmtTime(d.startedAtUtc)}'),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(fmtDuration(d.duration(now)), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, fontFeatures: [FontFeature.tabularFigures()])),
                  if (canResolve) ...[
                    const SizedBox(width: 12),
                    FilledButton(onPressed: () => _resolve(d), child: const Text('Root cause & resolve')),
                  ],
                ]),
              ),
            ),
          const SectionTitle('Recent'),
          for (final d in closed)
            Card(
              child: ListTile(
                title: Text('${d.machineCode} · ${d.reasonCategory?.name ?? '-'} · ${fmtDuration(d.duration(now))}'),
                subtitle: Text('${fmtTime(d.startedAtUtc)} → ${fmtTime(d.endedAtUtc)}\n${d.notes ?? ''}'),
                isThreeLine: true,
              ),
            ),
        ]);
      },
    );
  }
}

class _ResolveDialog extends StatefulWidget {
  const _ResolveDialog({required this.downtime});
  final Downtime downtime;

  @override
  State<_ResolveDialog> createState() => _ResolveDialogState();
}

class _ResolveDialogState extends State<_ResolveDialog> {
  final _key = GlobalKey<FormState>();
  final _notes = TextEditingController();
  DowntimeReason? _reason;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text('Resolve downtime — ${widget.downtime.machineCode}'),
        content: SizedBox(
          width: 420,
          child: Form(
            key: _key,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              DropdownButtonFormField<DowntimeReason>(
                isExpanded: true,
                initialValue: _reason,
                decoration: const InputDecoration(labelText: 'Root cause category'),
                items: [for (final r in DowntimeReason.values) DropdownMenuItem(value: r, child: Text(r.name))],
                onChanged: (v) => setState(() => _reason = v),
                validator: (v) => v == null ? 'Select a category' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _notes,
                maxLines: 3,
                maxLength: 500,
                decoration: const InputDecoration(labelText: 'Short description'),
                validator: (v) => (v == null || v.trim().length < 5) ? 'At least 5 characters' : null,
              ),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () {
            if (_key.currentState!.validate()) Navigator.pop(context, (_reason!, _notes.text.trim()));
          }, child: const Text('Resolve')),
        ],
      );
}
