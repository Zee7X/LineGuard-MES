import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/lineguard_api.dart';
import '../../core/api/models.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/realtime/live_data.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/common.dart';
import 'live_chart.dart';

final selectedMachineProvider = NotifierProvider<_Selected, String?>(_Selected.new);

class _Selected extends Notifier<String?> {
  @override
  String? build() => null;
  void select(String? id) => state = id;
}

/// Current-shift OEE for all machines, refreshed every 30 s.
final oeeProvider = StreamProvider.autoDispose<List<Oee>>((ref) async* {
  final api = ref.watch(apiProvider);
  while (true) {
    try {
      yield await api.oeeAll();
    } catch (_) {}
    await Future<void>.delayed(const Duration(seconds: 30));
  }
});

/// FR-3.1/3.2/3.4: live line overview, telemetry charts and OEE.
class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final machines = ref.watch(machinesProvider);
    final selectedId = ref.watch(selectedMachineProvider);

    return AsyncBody(
      value: machines,
      onRetry: () => ref.invalidate(machinesProvider),
      builder: (list) {
        if (list.isEmpty) return const Center(child: Text('No machines configured.'));
        final selected = list.firstWhere((m) => m.machine.id == selectedId, orElse: () => list.first);
        final lines = <String, List<MachineOverview>>{};
        for (final m in list) {
          lines.putIfAbsent(m.machine.lineArea, () => []).add(m);
        }
        return LayoutBuilder(builder: (context, c) {
          final wide = c.maxWidth > 1100;
          final overview = ListView(padding: const EdgeInsets.all(8), children: [
            for (final entry in lines.entries) ...[
              SectionTitle('Line ${entry.key}'),
              Wrap(children: [
                for (final m in entry.value)
                  _MachineCard(
                    overview: m,
                    selected: m.machine.id == selected.machine.id,
                    onTap: () => ref.read(selectedMachineProvider.notifier).select(m.machine.id),
                  ),
              ]),
            ],
            const SectionTitle('OEE — current shift'),
            const _OeeStrip(),
          ]);
          final detail = _MachineDetail(overview: selected);
          return wide
              ? Row(children: [SizedBox(width: 560, child: overview), const VerticalDivider(width: 1), Expanded(child: detail)])
              : ListView(children: [SizedBox(height: 480, child: overview), SizedBox(height: 720, child: detail)]);
        });
      },
    );
  }
}

class _MachineCard extends StatelessWidget {
  const _MachineCard({required this.overview, required this.selected, required this.onTap});
  final MachineOverview overview;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final m = overview.machine;
    final t = overview.latest;
    final color = LgColors.forState(m.status);
    return SizedBox(
      width: 260,
      child: Card(
        shape: RoundedRectangleBorder(
          side: BorderSide(color: selected ? Colors.white : color, width: selected ? 3 : 2),
          borderRadius: BorderRadius.circular(8),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(width: 14, height: 14, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                const SizedBox(width: 8),
                Text(m.code, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const Spacer(),
                StatusChip(m.status.name, color),
              ]),
              const SizedBox(height: 4),
              Text(m.name, style: const TextStyle(fontSize: 12, color: Colors.white70), overflow: TextOverflow.ellipsis),
              const Divider(),
              _metric('Temp', t == null ? '--' : '${t.temperatureC.toStringAsFixed(1)} °C', t != null && t.temperatureC > m.maxTempC),
              _metric('Pressure', t == null ? '--' : '${t.pressureBar.toStringAsFixed(2)} bar', t != null && t.pressureBar > m.maxPressureBar),
              _metric('Conveyor', t == null ? '--' : '${t.conveyorSpeed.toStringAsFixed(1)} RPM', false),
              const SizedBox(height: 4),
              Row(children: [
                if (overview.openAlerts > 0) StatusChip('${overview.openAlerts} ALARM', LgColors.fault),
                if (overview.openAlerts > 0 && overview.hasOpenDowntime) const SizedBox(width: 6),
                if (overview.hasOpenDowntime) const StatusChip('DOWNTIME', LgColors.warning),
              ]),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _metric(String label, String value, bool over) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 1),
        child: Row(children: [
          SizedBox(width: 80, child: Text(label, style: const TextStyle(color: Colors.white60))),
          Text(value, style: TextStyle(fontWeight: FontWeight.w600, color: over ? LgColors.fault : null)),
        ]),
      );
}

class _OeeStrip extends ConsumerWidget {
  const _OeeStrip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final oee = ref.watch(oeeProvider);
    return oee.when(
      loading: () => const Padding(padding: EdgeInsets.all(16), child: LinearProgressIndicator()),
      error: (e, _) => const Text('OEE unavailable'),
      data: (list) => Wrap(children: [
        for (final o in list)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(children: [
                Text(o.machineCode, style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                OeeGauge(label: 'OEE', value: o.oee),
                const SizedBox(height: 4),
                Text('A ${pct(o.availability)} · P ${pct(o.performance)} · Q ${pct(o.quality)}', style: const TextStyle(fontSize: 11)),
                Text('Output ${o.goodOutput}/${o.totalOutput}', style: const TextStyle(fontSize: 11, color: Colors.white60)),
              ]),
            ),
          ),
      ]),
    );
  }
}

class _MachineDetail extends ConsumerStatefulWidget {
  const _MachineDetail({required this.overview});
  final MachineOverview overview;

  @override
  ConsumerState<_MachineDetail> createState() => _MachineDetailState();
}

class _MachineDetailState extends ConsumerState<_MachineDetail> {
  @override
  void initState() {
    super.initState();
    _preload();
  }

  @override
  void didUpdateWidget(covariant _MachineDetail old) {
    super.didUpdateWidget(old);
    if (old.overview.machine.id != widget.overview.machine.id) _preload();
  }

  void _preload() => Future.microtask(() => ref.read(telemetryWindowProvider.notifier).preload(widget.overview.machine.id));

  Future<void> _inject(AnomalyScenario s) async {
    try {
      await ref.read(apiProvider).injectAnomaly(widget.overview.machine.id, s);
      if (mounted) showOk(context, 'Scenario ${s.name} sent to ${widget.overview.machine.code}');
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.overview.machine;
    final samples = ref.watch(telemetryWindowProvider.select((w) => w[m.id] ?? const <Telemetry>[]));
    final perms = ref.watch(permissionsProvider);

    return Padding(
      padding: const EdgeInsets.all(8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionTitle('${m.code} — ${m.name}', trailing: StatusChip(m.status.name, LgColors.forState(m.status))),
        Expanded(
          child: LiveChart(
            title: 'Temperature (°C)',
            unit: '°C',
            samples: samples,
            value: (t) => t.temperatureC,
            threshold: (t) => t.maxTempC,
            color: Colors.orangeAccent,
          ),
        ),
        Expanded(
          child: LiveChart(
            title: 'Pressure (bar)',
            unit: 'bar',
            samples: samples,
            value: (t) => t.pressureBar,
            threshold: (t) => t.maxPressureBar,
            color: Colors.lightBlueAccent,
          ),
        ),
        if (perms.simulator)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                const Text('Demo / QA anomaly injection:', style: TextStyle(fontWeight: FontWeight.bold)),
                OutlinedButton.icon(onPressed: () => _inject(AnomalyScenario.OVERHEAT), icon: const Icon(Icons.local_fire_department), label: const Text('Overheat')),
                OutlinedButton.icon(onPressed: () => _inject(AnomalyScenario.PRESSURE_SPIKE), icon: const Icon(Icons.compress), label: const Text('Pressure spike')),
                OutlinedButton.icon(onPressed: () => _inject(AnomalyScenario.EMERGENCY_STOP), icon: const Icon(Icons.dangerous), label: const Text('E-Stop')),
                TextButton.icon(onPressed: () => _inject(AnomalyScenario.CLEAR), icon: const Icon(Icons.clear), label: const Text('Clear')),
              ]),
            ),
          ),
      ]),
    );
  }
}
