import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/lineguard_api.dart';
import '../../core/api/models.dart';
import '../../core/auth/auth_controller.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/common.dart';

typedef AuditFilter = ({String? entity, String? userId, String? action, DateTime? from, DateTime? to, int page});

final auditProvider = FutureProvider.autoDispose.family<AuditPage, AuditFilter>((ref, f) => ref
    .read(apiProvider)
    .auditLogs(entityName: f.entity, userId: f.userId, action: f.action, fromUtc: f.from, toUtc: f.to, page: f.page));

const _entities = ['ProductionBatch', 'QcInspection', 'DowntimeLog', 'AlertEvent', 'Machine', 'User', 'Product'];
const _actions = ['INSERT', 'UPDATE', 'SOFT_DELETE'];

/// FR-7.3: filter the immutable audit trail and verify its hash chain.
class AuditPageView extends ConsumerStatefulWidget {
  const AuditPageView({super.key});

  @override
  ConsumerState<AuditPageView> createState() => _AuditPageViewState();
}

class _AuditPageViewState extends ConsumerState<AuditPageView> {
  String? _entity;
  String? _action;
  final _user = TextEditingController();
  DateTimeRange? _range;
  int _page = 1;
  ChainVerification? _verification;
  bool _verifying = false;

  AuditFilter get _filter => (
        entity: _entity,
        userId: _user.text.trim().isEmpty ? null : _user.text.trim(),
        action: _action,
        from: _range?.start,
        to: _range?.end.add(const Duration(days: 1)),
        page: _page,
      );

  @override
  void dispose() {
    _user.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    setState(() => _verifying = true);
    try {
      final v = await ref.read(apiProvider).verifyAuditChain();
      setState(() => _verification = v);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(auditProvider(_filter));
    final canVerify = ref.watch(permissionsProvider).auditVerify;

    return ListView(padding: const EdgeInsets.all(8), children: [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
            DropdownButton<String?>(
              value: _entity,
              hint: const Text('Entity'),
              items: [const DropdownMenuItem(value: null, child: Text('All entities')), for (final e in _entities) DropdownMenuItem(value: e, child: Text(e))],
              onChanged: (v) => setState(() {
                _entity = v;
                _page = 1;
              }),
            ),
            DropdownButton<String?>(
              value: _action,
              hint: const Text('Action'),
              items: [const DropdownMenuItem(value: null, child: Text('All actions')), for (final a in _actions) DropdownMenuItem(value: a, child: Text(a))],
              onChanged: (v) => setState(() {
                _action = v;
                _page = 1;
              }),
            ),
            SizedBox(
              width: 300,
              child: TextField(
                controller: _user,
                decoration: const InputDecoration(labelText: 'User ID (UUID)', isDense: true),
                onSubmitted: (_) => setState(() => _page = 1),
              ),
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.date_range),
              label: Text(_range == null ? 'Any time' : '${_range!.start.toString().substring(0, 10)} → ${_range!.end.toString().substring(0, 10)}'),
              onPressed: () async {
                final r = await showDateRangePicker(context: context, firstDate: DateTime(2024), lastDate: DateTime.now());
                setState(() {
                  _range = r;
                  _page = 1;
                });
              },
            ),
            if (canVerify)
              FilledButton.icon(
                onPressed: _verifying ? null : _verify,
                icon: const Icon(Icons.link),
                label: const Text('Verify hash chain'),
              ),
          ]),
        ),
      ),
      if (_verification != null)
        Card(
          color: (_verification!.isValid ? LgColors.running : LgColors.fault).withValues(alpha: 0.2),
          child: ListTile(
            leading: Icon(_verification!.isValid ? Icons.verified : Icons.gpp_bad, color: _verification!.isValid ? LgColors.running : LgColors.fault),
            title: Text(_verification!.isValid
                ? 'Audit chain intact — ${_verification!.checkedRows} rows verified'
                : 'TAMPERING DETECTED at row ${_verification!.firstBrokenId}'),
            subtitle: _verification!.reason == null ? null : Text(_verification!.reason!),
          ),
        ),
      AsyncBody(
        value: data,
        onRetry: () => ref.invalidate(auditProvider(_filter)),
        builder: (page) {
          final pages = (page.totalCount / page.pageSize).ceil().clamp(1, 1 << 30);
          return Column(children: [
            for (final a in page.items) _AuditTile(a),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              IconButton(onPressed: _page > 1 ? () => setState(() => _page--) : null, icon: const Icon(Icons.chevron_left)),
              Text('Page $_page / $pages · ${page.totalCount} records'),
              IconButton(onPressed: _page < pages ? () => setState(() => _page++) : null, icon: const Icon(Icons.chevron_right)),
            ]),
          ]);
        },
      ),
    ]);
  }
}

class _AuditTile extends StatelessWidget {
  const _AuditTile(this.a);
  final AuditLog a;

  String _pretty(String? json) {
    if (json == null) return '-';
    try {
      return const JsonEncoder.withIndent('  ').convert(jsonDecode(json));
    } catch (_) {
      return json;
    }
  }

  @override
  Widget build(BuildContext context) => Card(
        child: ExpansionTile(
          title: Text('#${a.id} ${a.action} ${a.entityName}'),
          subtitle: Text('${fmtTime(a.timestampUtc)} · ${a.userRole} ${a.userId ?? ''} · ${a.ipAddress ?? ''}'),
          childrenPadding: const EdgeInsets.all(12),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectableText('Entity: ${a.entityId}\nDevice: ${a.deviceId ?? '-'}\nRowHash: ${a.rowHash}', style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
            const SizedBox(height: 8),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: SelectableText('OLD\n${_pretty(a.oldValuesJson)}', style: const TextStyle(fontFamily: 'monospace', fontSize: 12))),
              Expanded(child: SelectableText('NEW\n${_pretty(a.newValuesJson)}', style: const TextStyle(fontFamily: 'monospace', fontSize: 12))),
            ]),
          ],
        ),
      );
}
