import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/lineguard_api.dart';
import '../../core/api/models.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/realtime/live_data.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/cards.dart';
import '../../ui/widgets/common.dart';
import '../alarms/alarms_page.dart';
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

double _avg(Iterable<double> v) => v.isEmpty ? 0 : v.reduce((a, b) => a + b) / v.length;

/// FR-3.1/3.2/3.4 in a bento layout: KPI tiles, plant status, live trends, alarms and the machine table.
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

        return LayoutBuilder(builder: (context, c) {
          const gap = 14.0;
          final w = c.maxWidth;

          final oee = _OeeScoreCard();
          final availability = _AvailabilityCard();
          final process = _ProcessCard(overview: selected);
          final status = _PlantStatusCard(machines: list);
          final temp = _TrendCard(overview: selected, metric: _Metric.temperature);
          final pressure = _TrendCard(overview: selected, metric: _Metric.pressure);
          final output = _OutputCard();
          final alarms = const _AlarmsCard();
          final table = _MachinesCard(machines: list, selectedId: selected.machine.id);
          final live = _LiveDetailCard(overview: selected);

          if (w >= 1200) {
            return ListView(padding: EdgeInsets.zero, children: [
              SizedBox(
                height: 200,
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Expanded(child: oee),
                  const SizedBox(width: gap),
                  Expanded(child: availability),
                  const SizedBox(width: gap),
                  Expanded(child: process),
                  const SizedBox(width: gap),
                  Expanded(child: status),
                ]),
              ),
              const SizedBox(height: gap),
              SizedBox(
                height: 360,
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Expanded(
                    flex: 5,
                    child: Column(children: [
                      Expanded(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Expanded(child: temp),
                        const SizedBox(width: gap),
                        Expanded(child: pressure),
                      ])),
                      const SizedBox(height: gap),
                      Expanded(child: output),
                    ]),
                  ),
                  const SizedBox(width: gap),
                  Expanded(flex: 7, child: alarms),
                ]),
              ),
              const SizedBox(height: gap),
              table,
              const SizedBox(height: gap),
              SizedBox(height: 380, child: live),
            ]);
          }

          if (w >= 700) {
            // Tablet: two-column bento.
            Widget pair(Widget a, Widget b, double h) => SizedBox(
                  height: h,
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Expanded(child: a), const SizedBox(width: gap), Expanded(child: b)]),
                );
            return ListView(padding: EdgeInsets.zero, children: [
              pair(oee, availability, 200),
              const SizedBox(height: gap),
              pair(process, status, 200),
              const SizedBox(height: gap),
              pair(temp, pressure, 180),
              const SizedBox(height: gap),
              SizedBox(height: 170, child: output),
              const SizedBox(height: gap),
              SizedBox(height: 320, child: alarms),
              const SizedBox(height: gap),
              table,
              const SizedBox(height: gap),
              SizedBox(height: 380, child: live),
            ]);
          }

          // Phone: single column, most important first.
          return ListView(padding: const EdgeInsets.only(bottom: 12), children: [
            SizedBox(height: 190, child: status),
            const SizedBox(height: gap),
            SizedBox(height: 190, child: oee),
            const SizedBox(height: gap),
            SizedBox(height: 330, child: alarms),
            const SizedBox(height: gap),
            SizedBox(height: 200, child: process),
            const SizedBox(height: gap),
            SizedBox(height: 170, child: temp),
            const SizedBox(height: gap),
            SizedBox(height: 170, child: pressure),
            const SizedBox(height: gap),
            SizedBox(height: 190, child: availability),
            const SizedBox(height: gap),
            SizedBox(height: 170, child: output),
            const SizedBox(height: gap),
            table,
          ]);
        });
      },
    );
  }
}

// ---------------------------------------------------------------- KPI tiles

class _OeeScoreCard extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(oeeProvider).value ?? const <Oee>[];
    final v = _avg(list.map((o) => o.oee));
    final score = (v * 100).round();
    final label = v >= 0.85 ? 'World class' : v >= 0.6 ? 'Good' : v >= 0.4 ? 'Fair' : 'Needs attention';
    return LgCard(
      icon: Icons.speed_rounded,
      title: 'OEE Score',
      trailing: const Text('this shift', style: TextStyle(color: LgColors.inkSoft, fontSize: 12)),
      height: double.infinity,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        BigValue('$score', suffix: '/100', caption: label),
        const Spacer(),
        ScoreBar(value: v),
      ]),
    );
  }
}

class _AvailabilityCard extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(oeeProvider).value ?? const <Oee>[];
    final a = _avg(list.map((o) => o.availability));
    final q = _avg(list.map((o) => o.quality));
    final p = _avg(list.map((o) => o.performance));
    return LgCard(
      icon: Icons.timelapse_rounded,
      title: 'Availability',
      trailing: const Text('run vs planned', style: TextStyle(color: LgColors.inkSoft, fontSize: 12)),
      height: double.infinity,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        BigValue((a * 100).toStringAsFixed(0), suffix: '%', size: 32),
        const Spacer(),
        GradientScale(value: a, labels: const ['Poor', 'Fair', 'Good', 'World class']),
        const SizedBox(height: 8),
        Text('Performance ${pct(p)} · Quality ${pct(q)}', style: const TextStyle(fontSize: 12, color: LgColors.inkSoft)),
      ]),
    );
  }
}

class _ProcessCard extends StatelessWidget {
  const _ProcessCard({required this.overview});
  final MachineOverview overview;

  @override
  Widget build(BuildContext context) {
    final m = overview.machine;
    final t = overview.latest;
    Widget metric(String label, String value, String unit) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontSize: 11, color: LgColors.inkSoft)),
          Text.rich(TextSpan(children: [
            TextSpan(text: value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
            TextSpan(text: ' $unit', style: const TextStyle(fontSize: 12, color: LgColors.inkSoft)),
          ])),
        ]);
    return LgCard(
      icon: Icons.thermostat_rounded,
      title: 'Process · ${m.code}',
      trailing: StatusPill(m.status.name, LgColors.forState(m.status), dense: true),
      height: double.infinity,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: metric('TEMP', t == null ? '--' : t.temperatureC.toStringAsFixed(1), '°C')),
          Expanded(child: metric('PRESSURE', t == null ? '--' : t.pressureBar.toStringAsFixed(2), 'bar')),
          Expanded(child: metric('SPEED', t == null ? '--' : t.conveyorSpeed.toStringAsFixed(0), 'RPM')),
        ]),
        const Spacer(),
        LevelSegments(value: t?.temperatureC ?? 0, max: m.maxTempC),
        const SizedBox(height: 6),
        LevelSegments(value: t?.pressureBar ?? 0, max: m.maxPressureBar),
      ]),
    );
  }
}

class _PlantStatusCard extends StatelessWidget {
  const _PlantStatusCard({required this.machines});
  final List<MachineOverview> machines;

  @override
  Widget build(BuildContext context) {
    int count(bool Function(MachineState) f) => machines.where((m) => f(m.machine.status)).length;
    final running = count((s) => s == MachineState.RUNNING);
    final warning = count((s) => s == MachineState.WARNING || s == MachineState.IDLE);
    final fault = count((s) => s == MachineState.FAULT || s == MachineState.STOPPED);
    final maint = count((s) => s == MachineState.MAINTENANCE);
    final total = machines.length;
    final ok = fault == 0 && warning == 0;
    return LgCard(
      icon: Icons.factory_outlined,
      title: 'Plant Status',
      height: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
      child: Column(children: [
        Expanded(
          child: DonutWithLegend(
            size: 104,
            centerLabel: total == 0 ? '-' : '${(100 * running / total).round()}%',
            segments: [
              DonutSegment('Running', running.toDouble(), LgColors.running),
              DonutSegment('Warning', warning.toDouble(), LgColors.warning),
              DonutSegment('Fault / stop', fault.toDouble(), LgColors.fault),
              if (maint > 0) DonutSegment('Maintenance', maint.toDouble(), LgColors.maintenance),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(color: (ok ? LgColors.running : LgColors.fault).withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            Icon(ok ? Icons.check_circle_rounded : Icons.error_rounded, size: 18, color: ok ? LgColors.running : LgColors.fault),
            const SizedBox(width: 8),
            Expanded(
              child: Text(ok ? 'All machines running normally' : '${fault + warning} machine(s) need attention',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500), overflow: TextOverflow.ellipsis),
            ),
          ]),
        ),
      ]),
    );
  }
}

enum _Metric { temperature, pressure }

class _TrendCard extends ConsumerStatefulWidget {
  const _TrendCard({required this.overview, required this.metric});
  final MachineOverview overview;
  final _Metric metric;

  @override
  ConsumerState<_TrendCard> createState() => _TrendCardState();
}

class _TrendCardState extends ConsumerState<_TrendCard> {
  @override
  void initState() {
    super.initState();
    _preload();
  }

  @override
  void didUpdateWidget(covariant _TrendCard old) {
    super.didUpdateWidget(old);
    if (old.overview.machine.id != widget.overview.machine.id) _preload();
  }

  void _preload() => Future.microtask(() => ref.read(telemetryWindowProvider.notifier).preload(widget.overview.machine.id));

  @override
  Widget build(BuildContext context) {
    final m = widget.overview.machine;
    final samples = ref.watch(telemetryWindowProvider.select((w) => w[m.id] ?? const <Telemetry>[]));
    final isTemp = widget.metric == _Metric.temperature;
    final values = [for (final t in samples) isTemp ? t.temperatureC : t.pressureBar];
    final limit = isTemp ? m.maxTempC : m.maxPressureBar;
    final current = values.isEmpty ? null : values.last;
    final over = current != null && current > limit;
    return LgCard(
      title: isTemp ? 'Temperature' : 'Pressure',
      icon: isTemp ? Icons.device_thermostat_rounded : Icons.compress_rounded,
      height: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text.rich(TextSpan(children: [
          TextSpan(text: current == null ? '--' : current.toStringAsFixed(isTemp ? 1 : 2),
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: over ? LgColors.fault : LgColors.ink)),
          TextSpan(text: isTemp ? ' °C' : ' bar', style: const TextStyle(color: LgColors.inkSoft)),
          TextSpan(text: '   max ${limit.toStringAsFixed(isTemp ? 0 : 1)}', style: const TextStyle(color: LgColors.inkSoft, fontSize: 12)),
        ])),
        const SizedBox(height: 6),
        Expanded(child: Sparkline(values: values, threshold: limit, color: isTemp ? const Color(0xFFFF7A59) : LgColors.primary)),
      ]),
    );
  }
}

class _OutputCard extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(oeeProvider).value ?? const <Oee>[];
    final total = list.fold<int>(0, (a, o) => a + o.totalOutput);
    final good = list.fold<int>(0, (a, o) => a + o.goodOutput);
    final downtimeMin = list.fold<double>(0, (a, o) => a + o.downtimeSec) / 60;
    Widget row(IconData icon, String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(color: LgColors.surfaceMuted, borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              Icon(icon, size: 18),
              const SizedBox(width: 10),
              Expanded(child: Text(label)),
              Text(value, style: const TextStyle(color: LgColors.inkSoft)),
            ]),
          ),
        );
    return LgCard(
      title: 'Shift output',
      icon: Icons.inventory_2_outlined,
      height: double.infinity,
      child: SingleChildScrollView(
        child: Column(children: [
          row(Icons.verified_outlined, 'Batches released (QC PASS)', '$good of $total'),
          row(Icons.timer_off_outlined, 'Downtime this shift', '${downtimeMin.toStringAsFixed(1)} min'),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- Alarms & machines

class _AlarmsCard extends ConsumerWidget {
  const _AlarmsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alarms = ref.watch(activeAlertsProvider);
    final canAck = ref.watch(permissionsProvider).productionFloor;
    final narrow = MediaQuery.sizeOf(context).width < 600;
    return LgCard(
      title: 'Active alarms',
      icon: Icons.notifications_active_outlined,
      trailing: alarms.value?.isNotEmpty == true ? StatusPill('${alarms.value!.length} open', LgColors.fault, dense: true) : null,
      height: double.infinity,
      child: alarms.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => const Center(child: Text('Alarms unavailable')),
        data: (list) => list.isEmpty
            ? const Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.check_circle_rounded, color: LgColors.running, size: 40),
                  SizedBox(height: 8),
                  Text('No active alarms', style: TextStyle(color: LgColors.inkSoft)),
                ]),
              )
            : SingleChildScrollView(
                child: LgTable(
                  columns: narrow ? const ['Machine', 'Value', 'Status'] : const ['Machine', 'Metric', 'Value / limit', 'Time', 'Status'],
                  flex: narrow ? const [3, 3, 3] : const [3, 3, 3, 2, 3],
                  rows: [
                    for (final a in list)
                      [
                        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(a.machineCode, style: const TextStyle(fontWeight: FontWeight.w600)),
                          Text('Line ${a.lineArea}', style: const TextStyle(fontSize: 12, color: LgColors.inkSoft)),
                        ]),
                        if (!narrow) Text(a.metricName),
                        Text('${a.recordedValue.toStringAsFixed(1)} / ${a.thresholdValue.toStringAsFixed(0)}'),
                        if (!narrow) Text(fmtTime(a.createdAtUtc).substring(11, 16)),
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          Flexible(child: StatusPill(a.severity.name, LgColors.forSeverity(a.severity), dense: narrow)),
                          if (canAck)
                            IconButton(
                              tooltip: 'Acknowledge',
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.task_alt_rounded, size: 20),
                              onPressed: () => acknowledgeAlert(context, ref, a),
                            ),
                        ]),
                      ],
                  ],
                ),
              ),
      ),
    );
  }
}

class _MachinesCard extends ConsumerWidget {
  const _MachinesCard({required this.machines, required this.selectedId});
  final List<MachineOverview> machines;
  final String selectedId;

  Future<void> _inject(BuildContext context, WidgetRef ref, MachineOverview m, AnomalyScenario s) async {
    try {
      await ref.read(apiProvider).injectAnomaly(m.machine.id, s);
      if (context.mounted) showOk(context, 'Scenario ${s.name} sent to ${m.machine.code}');
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canSimulate = ref.watch(permissionsProvider).simulator;
    final narrow = MediaQuery.sizeOf(context).width < 600;
    final selected = machines.indexWhere((m) => m.machine.id == selectedId);
    return LgCard(
      title: 'Machines',
      icon: Icons.precision_manufacturing_outlined,
      trailing: canSimulate
          ? PopupMenuButton<AnomalyScenario>(
              tooltip: 'Demo / QA anomaly injection',
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              color: LgColors.surface,
              onSelected: (s) => _inject(context, ref, machines[selected < 0 ? 0 : selected], s),
              itemBuilder: (_) => const [
                PopupMenuItem(value: AnomalyScenario.OVERHEAT, child: Text('Inject overheat')),
                PopupMenuItem(value: AnomalyScenario.PRESSURE_SPIKE, child: Text('Inject pressure spike')),
                PopupMenuItem(value: AnomalyScenario.EMERGENCY_STOP, child: Text('Emergency stop')),
                PopupMenuItem(value: AnomalyScenario.CLEAR, child: Text('Clear anomaly')),
              ],
              child: const Padding(padding: EdgeInsets.all(4), child: Icon(Icons.more_horiz_rounded)),
            )
          : null,
      child: LgTable(
        selectedRow: selected,
        onRowTap: (i) => ref.read(selectedMachineProvider.notifier).select(machines[i].machine.id),
        columns: narrow ? const ['Machine', 'Temp', 'Status'] : const ['Machine', 'Line', 'Temp (°C)', 'Pressure (bar)', 'Speed', 'Alarms', 'Status'],
        flex: narrow ? const [4, 2, 3] : const [4, 1, 2, 2, 2, 2, 3],
        rows: [
          for (final m in machines)
            [
              Row(children: [
                Container(width: 10, height: 10, decoration: BoxDecoration(color: LgColors.forState(m.machine.status), shape: BoxShape.circle)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(m.machine.code, style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text(m.machine.name, style: const TextStyle(fontSize: 12, color: LgColors.inkSoft), overflow: TextOverflow.ellipsis),
                  ]),
                ),
              ]),
              if (!narrow) Text(m.machine.lineArea),
              Text(m.latest == null ? '--' : m.latest!.temperatureC.toStringAsFixed(1),
                  style: TextStyle(color: (m.latest?.temperatureC ?? 0) > m.machine.maxTempC ? LgColors.fault : null)),
              if (!narrow)
                Text(m.latest == null ? '--' : m.latest!.pressureBar.toStringAsFixed(2),
                    style: TextStyle(color: (m.latest?.pressureBar ?? 0) > m.machine.maxPressureBar ? LgColors.fault : null)),
              if (!narrow) Text(m.latest == null ? '--' : m.latest!.conveyorSpeed.toStringAsFixed(0)),
              if (!narrow) Text(m.openAlerts == 0 ? '—' : '${m.openAlerts}', style: TextStyle(color: m.openAlerts > 0 ? LgColors.fault : LgColors.inkSoft)),
              StatusPill(m.hasOpenDowntime ? 'DOWNTIME' : m.machine.status.name, m.hasOpenDowntime ? LgColors.fault : LgColors.forState(m.machine.status)),
            ],
        ],
      ),
    );
  }
}

/// Detailed rolling 60 s charts for the selected machine (FR-3.2).
class _LiveDetailCard extends ConsumerWidget {
  const _LiveDetailCard({required this.overview});
  final MachineOverview overview;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = overview.machine;
    final samples = ref.watch(telemetryWindowProvider.select((w) => w[m.id] ?? const <Telemetry>[]));
    return LgCard(
      title: 'Live telemetry · ${m.code} · last 60 s',
      icon: Icons.show_chart_rounded,
      height: double.infinity,
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: LiveChart(title: 'Temperature', unit: '°C', samples: samples, value: (t) => t.temperatureC, threshold: (t) => t.maxTempC, color: const Color(0xFFFF7A59)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: LiveChart(title: 'Pressure', unit: 'bar', samples: samples, value: (t) => t.pressureBar, threshold: (t) => t.maxPressureBar, color: LgColors.primary),
        ),
      ]),
    );
  }
}
