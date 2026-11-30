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

/// Plant-level shift KPIs. Performance, quality and OEE are null until something has been produced this shift,
/// so an idle start of shift reads "no output yet" instead of a misleading 0 %.
class _PlantKpi {
  _PlantKpi(List<Oee> list)
      : machines = list.length,
        total = list.fold(0, (a, o) => a + o.totalOutput),
        good = list.fold(0, (a, o) => a + o.goodOutput),
        pending = list.fold(0, (a, o) => a + o.pendingQcOutput),
        downtimeMin = list.fold<double>(0, (a, o) => a + o.downtimeSec) / 60,
        availability = list.isEmpty ? null : _avg(list.map((o) => o.availability)),
        _perf = _avg(list.map((o) => o.performance)),
        _oee = _avg(list.map((o) => o.oee));

  final int machines;
  final int total;
  final int good;
  final int pending;
  final double downtimeMin;
  final double? availability;
  final double _perf;
  final double _oee;

  bool get hasOutput => total > 0;
  double? get performance => hasOutput ? _perf : null;
  double? get quality => hasOutput ? good / total : null;
  double? get oee => hasOutput ? _oee : null;
}

String _pctOrDash(double? v) => v == null ? '–' : pct(v);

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
            // KPI row + trends/alarms row fill the first screen; machines and live charts follow when scrolling.
            final h = c.maxHeight.isFinite ? c.maxHeight : 800.0;
            final row1 = ((h - gap) * 0.27).clamp(196.0, 220.0);
            final row2 = (h - row1 - gap).clamp(330.0, 520.0);
            return ListView(padding: EdgeInsets.zero, children: [
              SizedBox(
                height: row1,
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
                height: row2,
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
              SizedBox(height: 220, child: output),
              const SizedBox(height: gap),
              SizedBox(height: 340, child: alarms),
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
            SizedBox(height: 220, child: output),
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
    final kpi = _PlantKpi(ref.watch(oeeProvider).value ?? const <Oee>[]);
    final v = kpi.oee;
    final label = v == null
        ? 'No output yet this shift'
        : v >= 0.85
            ? 'World class'
            : v >= 0.6
                ? 'Good'
                : v >= 0.4
                    ? 'Fair'
                    : 'Needs attention';
    return LgCard(
      icon: Icons.speed_rounded,
      title: 'OEE Score',
      trailing: const Text('this shift', style: TextStyle(color: LgColors.inkSoft, fontSize: 12)),
      height: double.infinity,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        BigValue(v == null ? '—' : '${(v * 100).round()}', suffix: v == null ? null : '/100', caption: label, color: v == null ? LgColors.inkSoft : null),
        const Spacer(),
        ScoreBar(value: v ?? 0),
      ]),
    );
  }
}

class _AvailabilityCard extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kpi = _PlantKpi(ref.watch(oeeProvider).value ?? const <Oee>[]);
    final a = kpi.availability ?? 0;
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
        Text('Performance ${_pctOrDash(kpi.performance)} · Quality ${_pctOrDash(kpi.quality)}',
            style: const TextStyle(fontSize: 12, color: LgColors.inkSoft)),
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
      trailing: StatusPill(ok ? 'All normal' : '${fault + warning} need attention', ok ? LgColors.running : LgColors.fault, dense: true),
      height: double.infinity,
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
    final kpi = _PlantKpi(ref.watch(oeeProvider).value ?? const <Oee>[]);
    Widget tile(IconData icon, String label, String value, {Color? color}) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(color: LgColors.surfaceMuted, borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              Icon(icon, size: 20, color: color ?? LgColors.ink),
              const SizedBox(width: 10),
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: color ?? LgColors.ink)),
                  ),
                  Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: LgColors.inkSoft)),
                ]),
              ),
            ]),
          ),
        );
    return LgCard(
      title: 'Shift output',
      icon: Icons.inventory_2_outlined,
      height: double.infinity,
      child: Column(children: [
        Expanded(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            tile(Icons.scale_outlined, 'Lots weighed', '${kpi.total}'),
            const SizedBox(width: 10),
            tile(Icons.verified_outlined, 'Released (QC PASS)', '${kpi.good}', color: kpi.good > 0 ? LgColors.running : null),
          ]),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            tile(Icons.hourglass_top_rounded, 'Waiting for QC', '${kpi.pending}', color: kpi.pending > 0 ? LgColors.maintenance : null),
            const SizedBox(width: 10),
            tile(Icons.timer_off_outlined, 'Downtime', '${kpi.downtimeMin.toStringAsFixed(0)} min',
                color: kpi.downtimeMin > 0 ? LgColors.fault : null),
          ]),
        ),
      ]),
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
            ? const _AllClear()
            : SingleChildScrollView(
                child: LgTable(
                  columns: narrow ? const ['Machine', 'Value', 'Status'] : const ['Machine', 'Metric', 'Value / limit', 'Time', 'Status'],
                  flex: narrow ? const [3, 3, 4] : const [3, 3, 3, 2, 3],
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
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints.tightFor(width: 34, height: 34),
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

/// Shown instead of an empty alarm table: an "all clear" banner plus the most recent (acknowledged) alarms.
class _AllClear extends ConsumerWidget {
  const _AllClear();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recent = (ref.watch(alarmHistoryProvider).value ?? const <AlertEvent>[]).take(6).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: LgColors.running.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(16)),
        child: const Row(children: [
          Icon(Icons.check_circle_rounded, color: LgColors.running),
          SizedBox(width: 10),
          Expanded(child: Text('All clear — no active alarms', style: TextStyle(fontWeight: FontWeight.w600))),
        ]),
      ),
      const SizedBox(height: 14),
      const Text('Recent alarms', style: TextStyle(color: LgColors.inkSoft, fontSize: 12)),
      const SizedBox(height: 4),
      Expanded(
        child: recent.isEmpty
            ? const Center(child: Text('No alarms recorded yet', style: TextStyle(color: LgColors.inkSoft)))
            : SingleChildScrollView(
                child: LgTable(
                  columns: const ['Machine', 'Metric', 'Value / limit', 'Time'],
                  flex: const [3, 3, 3, 2],
                  rows: [
                    for (final a in recent)
                      [
                        Text(a.machineCode, style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text(a.metricName),
                        Text('${a.recordedValue.toStringAsFixed(1)} / ${a.thresholdValue.toStringAsFixed(0)}'),
                        Text(fmtTime(a.createdAtUtc).substring(11, 16), style: const TextStyle(color: LgColors.inkSoft)),
                      ],
                  ],
                ),
              ),
      ),
    ]);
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
