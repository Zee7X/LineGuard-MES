import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/lineguard_api.dart';
import '../../core/api/models.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/realtime/live_data.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/common.dart';

final alarmHistoryProvider = FutureProvider.autoDispose<List<AlertEvent>>((ref) {
  ref.watch(activeAlertsProvider); // refresh history when the active list changes
  return ref.read(apiProvider).alerts(take: 100);
});

/// FR-3.3: alarm list with mandatory acknowledgement notes.
class AlarmsPage extends ConsumerWidget {
  const AlarmsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(activeAlertsProvider);
    final history = ref.watch(alarmHistoryProvider);
    final canAck = ref.watch(permissionsProvider).productionFloor;

    return ListView(padding: EdgeInsets.zero, children: [
      SectionTitle('Active alarms (unacknowledged)',
          trailing: IconButton(onPressed: () => ref.invalidate(activeAlertsProvider), icon: const Icon(Icons.refresh))),
      AsyncBody(
        value: active,
        builder: (list) => list.isEmpty
            ? const Card(child: ListTile(leading: Icon(Icons.check_circle, color: LgColors.running), title: Text('No active alarms')))
            : Column(children: [for (final a in list) AlarmTile(alert: a, canAck: canAck)]),
      ),
      const SectionTitle('History'),
      AsyncBody(
        value: history,
        builder: (list) => Column(children: [for (final a in list) AlarmTile(alert: a, canAck: false)]),
      ),
    ]);
  }
}

class AlarmTile extends ConsumerWidget {
  const AlarmTile({super.key, required this.alert, required this.canAck});
  final AlertEvent alert;
  final bool canAck;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final color = LgColors.forSeverity(alert.severity);
    return Card(
      child: ListTile(
        leading: Icon(alert.isAcknowledged ? Icons.notifications_none : Icons.notification_important, color: color),
        title: Text('${alert.machineCode} · ${alert.metricName} ${alert.recordedValue.toStringAsFixed(2)} > ${alert.thresholdValue.toStringAsFixed(1)}'),
        subtitle: Text(alert.isAcknowledged
            ? '${fmtTime(alert.createdAtUtc)} · acknowledged ${fmtTime(alert.acknowledgedAtUtc)}: ${alert.acknowledgementNotes ?? ''}'
            : '${fmtTime(alert.createdAtUtc)} · line ${alert.lineArea}'),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          StatusChip(alert.severity.name, color),
          if (canAck && !alert.isAcknowledged) ...[
            const SizedBox(width: 8),
            FilledButton(onPressed: () => acknowledgeAlert(context, ref, alert), child: const Text('Acknowledge')),
          ],
        ]),
      ),
    );
  }
}

/// Acknowledge dialog with mandatory initial-action notes (FR-3.3). Shared by the alarms page and dashboard.
Future<void> acknowledgeAlert(BuildContext context, WidgetRef ref, AlertEvent alert) async {
  final ctrl = TextEditingController();
  final key = GlobalKey<FormState>();
  final notes = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Acknowledge ${alert.machineCode} ${alert.metricName}'),
      content: Form(
        key: key,
        child: TextFormField(
          controller: ctrl,
          autofocus: true,
          maxLength: 500,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Initial action taken'),
          validator: (v) => (v == null || v.trim().length < 3) ? 'Describe the action taken' : null,
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(onPressed: () {
          if (key.currentState!.validate()) Navigator.pop(ctx, ctrl.text.trim());
        }, child: const Text('Acknowledge')),
      ],
    ),
  );
  if (notes == null) return;
  try {
    await ref.read(activeAlertsProvider.notifier).acknowledge(alert.id, notes);
  } catch (e) {
    if (context.mounted) showError(context, e);
  }
}
