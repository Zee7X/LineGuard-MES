// Shared fake data and provider overrides for layout and screenshot tests (no backend needed).
// Data is deliberately "worst case": long names, many alarms, long notes.
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:lineguard_mes/core/api/models.dart';
import 'package:lineguard_mes/core/auth/auth_controller.dart';
import 'package:lineguard_mes/core/realtime/live_data.dart';
import 'package:lineguard_mes/core/realtime/plant_hub.dart';
import 'package:lineguard_mes/core/storage/secure_store.dart';
import 'package:lineguard_mes/features/admin/admin_page.dart';
import 'package:lineguard_mes/features/alarms/alarms_page.dart';
import 'package:lineguard_mes/features/audit/audit_page.dart';
import 'package:lineguard_mes/features/dashboard/dashboard_page.dart';
import 'package:lineguard_mes/features/qc/offline_drafts.dart';
import 'package:lineguard_mes/features/qc/qc_page.dart';
import 'package:lineguard_mes/features/reports/reports_page.dart';
import 'package:lineguard_mes/features/weighing/weighing_page.dart';

final now = DateTime.now().toUtc();

SessionUser userFor(UserRole role) => SessionUser(
      id: 'u-${role.name}',
      employeeId: role == UserRole.Admin ? 'ADM001' : 'SPV001',
      fullName: 'Rizick Pratama Wijayakusuma',
      role: role,
      shift: role == UserRole.Supervisor ? ShiftCode.Shift1 : null,
    );

Machine _m(String id, String code, String name, String line, double maxT, double maxP, MachineState s) => Machine(
    id: id, code: code, name: name, lineArea: line, maxTempC: maxT, maxPressureBar: maxP, idealCycleTimeSec: 1800, status: s, concurrencyToken: 'c');

final machines = [
  _m('m1', 'MX-01', 'Polymer Reactor R-101 Continuous Stirred Tank', 'L01', 200, 8, MachineState.WARNING),
  _m('m2', 'MX-02', 'Twin Screw Extruder EX-102', 'L01', 240, 15, MachineState.RUNNING),
  _m('m3', 'MX-03', 'HTST Pasteurizer PS-201', 'L02', 80, 4, MachineState.RUNNING),
  _m('m4', 'MX-04', 'Aseptic Filling Line FL-202', 'L02', 35, 3, MachineState.STOPPED),
  _m('m5', 'MX-05', 'Spray Dryer SD-301', 'L03', 190, 6, MachineState.MAINTENANCE),
];

Telemetry _t(Machine m, double temp, double p, double speed, DateTime at) => Telemetry(
    machineId: m.id, machineCode: m.code, lineArea: m.lineArea, temperatureC: temp, pressureBar: p, conveyorSpeed: speed,
    state: m.status, maxTempC: m.maxTempC, maxPressureBar: m.maxPressureBar, recordedAtUtc: at);

List<Telemetry> series(Machine m) {
  final r = Random(m.id.hashCode);
  return [
    for (var i = 0; i < 60; i++)
      _t(m, m.maxTempC * (0.9 + 0.07 * sin(i / 9) + 0.01 * r.nextDouble()), m.maxPressureBar * (0.75 + 0.05 * cos(i / 7) + 0.02 * r.nextDouble()),
          45, now.subtract(Duration(seconds: 60 - i))),
  ];
}

AlertEvent alert(String id, Machine m, String metric, double v, double max, AlertSeverity s, int minutesAgo, {bool acked = false}) => AlertEvent(
    id: id, machineId: m.id, machineCode: m.code, lineArea: m.lineArea, metricName: metric, recordedValue: v, thresholdValue: max,
    severity: s, createdAtUtc: now.subtract(Duration(minutes: minutesAgo)),
    acknowledgedAtUtc: acked ? now.subtract(Duration(minutes: minutesAgo - 1)) : null,
    acknowledgementNotes: acked ? 'Reduced heater setpoint by 5 °C and informed maintenance team on duty for inspection' : null);

final activeAlerts = [
  alert('a1', machines[0], 'Temperature', 212.6, 200, AlertSeverity.CRITICAL, 3),
  alert('a2', machines[0], 'Temperature', 204.1, 200, AlertSeverity.WARNING, 6),
  alert('a3', machines[3], 'Pressure', 3.4, 3, AlertSeverity.WARNING, 22),
  alert('a4', machines[1], 'Pressure', 15.9, 15, AlertSeverity.CRITICAL, 31),
  alert('a5', machines[2], 'Temperature', 81.2, 80, AlertSeverity.WARNING, 44),
];

BatchSummary batch(String id, Machine m, String order, String? lot, double target, double? actual, BatchStatus st, int minutesAgo, {bool override = false}) =>
    BatchSummary(
      id: id, orderNumber: order, batchCode: lot, machineId: m.id, machineCode: m.code, lineArea: m.lineArea, productCode: 'HDPE-5502',
      productName: 'HDPE Blow Molding Grade 5502 High Density Natural', targetWeightKg: target, tolerancePct: 2, actualWeightKg: actual,
      variancePct: actual == null ? null : (actual - target) / target * 100,
      weighingResult: actual == null ? null : (override ? 'OUT_OF_TOLERANCE_OVERRIDDEN' : 'WITHIN_TOLERANCE'),
      status: st, createdAtUtc: now.subtract(Duration(minutes: minutesAgo + 10)),
      weighedAtUtc: actual == null ? null : now.subtract(Duration(minutes: minutesAgo)), concurrencyToken: 'c');

final pendingQc = [
  QcPending(batch('b1', machines[0], 'PO-20261130-0007', 'LOT-20261130-L01-0004', 12500, 12731.250, BatchStatus.PENDING_QC, 12, override: true),
      QcInspection(id: 'q1', batchId: 'b1', decision: QcDecision.PENDING, concurrencyToken: 'c')),
  QcPending(batch('b2', machines[2], 'PO-20261130-0008', 'LOT-20261130-L02-0002', 250, 248.9, BatchStatus.PENDING_QC, 25),
      QcInspection(id: 'q2', batchId: 'b2', decision: QcDecision.PENDING, concurrencyToken: 'c')),
  QcPending(batch('b3', machines[1], 'PO-20261130-0005', 'LOT-20261130-L01-0003', 400, 404.0, BatchStatus.HOLD, 55),
      QcInspection(id: 'q3', batchId: 'b3', decision: QcDecision.HOLD, concurrencyToken: 'c', notes: 'Moisture borderline, resample')),
];

final openOrders = [
  batch('o1', machines[0], 'PO-20261130-0009', null, 12500, null, BatchStatus.PENDING_WEIGHING, 2),
  batch('o2', machines[2], 'PO-20261130-0010', null, 250, null, BatchStatus.PENDING_WEIGHING, 1),
];

Downtime downtime(String id, Machine m, int startedMinAgo, int? endedMinAgo, DowntimeReason? r) => Downtime(
    id: id, machineId: m.id, machineCode: m.code, startedAtUtc: now.subtract(Duration(minutes: startedMinAgo)),
    endedAtUtc: endedMinAgo == null ? null : now.subtract(Duration(minutes: endedMinAgo)), triggerState: MachineState.FAULT,
    reasonCategory: r, notes: r == null ? null : 'Bearing on conveyor drive replaced, alignment checked and guard re-closed by maintenance');

Oee oee(Machine m, double a, double p, double q, int total, int good) => Oee(
    machineId: m.id, machineCode: m.code, availability: a, performance: p, quality: q, oee: a * p * q, totalOutput: total, goodOutput: good,
    downtimeSec: (1 - a) * 28800);

final oees = [
  oee(machines[0], 0.93, 0.82, 0.96, 6, 5),
  oee(machines[1], 0.97, 0.88, 1.0, 8, 8),
  oee(machines[2], 0.99, 0.91, 0.95, 12, 11),
  oee(machines[3], 0.71, 0.64, 0.9, 10, 9),
  oee(machines[4], 0.0, 0.0, 0.0, 0, 0),
];

final report = ShiftReport(
  date: '2026-11-30', shift: ShiftCode.Shift1, totalBatches: 36, totalActualWeightKg: 128450.5, passCount: 30, holdCount: 2, rejectCount: 1,
  pendingQcCount: 3, rejectPct: 2.78, oee: oees,
  pareto: [ParetoItem(DowntimeReason.MECHANICAL, 3, 2520), ParetoItem(DowntimeReason.CLEANING_CIP, 1, 1800), ParetoItem(null, 1, 300)],
  criticalAlerts: activeAlerts.where((a) => a.severity == AlertSeverity.CRITICAL).toList(),
  batches: [for (final p in pendingQc) p.batch],
);

final auditPage = AuditPage([
  for (var i = 0; i < 6; i++)
    AuditLog(
      id: 1200 - i, userId: '9b3a1c2e-77aa-4f3e-9d10-${i}b3e5a1c2d4f', userRole: i.isEven ? 'Supervisor' : 'SYSTEM',
      action: i % 3 == 0 ? 'INSERT' : 'UPDATE', entityName: i.isEven ? 'ProductionBatch' : 'Machine', entityId: 'f1e2d3c4-b5a6-4789-9abc-def012345678',
      oldValuesJson: '{"Status":"PENDING_WEIGHING"}', newValuesJson: '{"Status":"PENDING_QC","ActualWeightKg":12731.25}', ipAddress: '10.20.30.40',
      deviceId: 'lg-6f1c2a7e-hmi-l01', timestampUtc: now.subtract(Duration(minutes: i * 7)), rowHash: 'a3f1' * 16),
], 1, 50, 1234);

final users = [
  for (final r in UserRole.values)
    UserAccount('id-${r.name}', '${r.name.substring(0, 3).toUpperCase()}001', 'Very Long Employee Name For ${r.label}', r, r != UserRole.PlantManager,
        r == UserRole.Operator ? now.add(const Duration(minutes: 10)) : null),
];

// ---------------------------------------------------------------- fake notifiers

class FakeAuth extends AuthController {
  FakeAuth(this.user);
  final SessionUser user;
  @override
  AuthState build() => SignedIn(user);
}

class FakeMachines extends MachinesNotifier {
  @override
  Future<List<MachineOverview>> build() async => [
        for (final m in machines)
          MachineOverview(m, series(m).last, m.id == 'm1' ? 2 : (m.id == 'm2' ? 1 : 0), m.status == MachineState.STOPPED),
      ];
}

class FakeAlerts extends ActiveAlertsNotifier {
  FakeAlerts([this.items]);
  final List<AlertEvent>? items;
  @override
  Future<List<AlertEvent>> build() async => items ?? activeAlerts;
}

class FakeWindow extends TelemetryWindowNotifier {
  @override
  Map<String, List<Telemetry>> build() => {for (final m in machines) m.id: series(m)};
  @override
  Future<void> preload(String machineId) async {}
}

class FakeScale extends ScaleNotifier {
  @override
  Map<String, ScaleReading> build() => {for (final m in machines) m.id: ScaleReading(m.id, m.lineArea, 12498.735, true, now)};
}

class FakeDowntime extends DowntimeNotifier {
  @override
  Future<List<Downtime>> build() async => [
        downtime('d1', machines[3], 75, null, null),
        downtime('d2', machines[0], 300, 240, DowntimeReason.MECHANICAL),
        downtime('d3', machines[2], 500, 470, DowntimeReason.CLEANING_CIP),
      ];
}

class MemoryStore extends SecureStore {
  @override
  Future<String?> readRefreshToken() async => null;
  @override
  Future<String?> readServerUrl() async => 'https://lineguard-api-9bgq.onrender.com';
  @override
  Future<String> deviceId() async => 'test';
}

/// Start of shift: everything running, no alarms, nothing produced yet (the "empty" dashboard).
List<Override> idleOverridesFor(UserRole role) => overridesFor(role, idle: true);

List<Override> overridesFor(UserRole role, {bool idle = false}) => [
      secureStoreProvider.overrideWithValue(MemoryStore()),
      authControllerProvider.overrideWith(() => FakeAuth(userFor(role))),
      plantHubProvider.overrideWithValue(null),
      hubStatusProvider.overrideWith((ref) => Stream.value(HubStatus.connected)),
      machinesProvider.overrideWith(FakeMachines.new),
      activeAlertsProvider.overrideWith(() => FakeAlerts(idle ? const [] : null)),
      telemetryWindowProvider.overrideWith(FakeWindow.new),
      scaleProvider.overrideWith(FakeScale.new),
      downtimeProvider.overrideWith(FakeDowntime.new),
      oeeProvider.overrideWith((ref) => Stream.value(idle ? [for (final m in machines) oee(m, 1, 0, 0, 0, 0)] : oees)),
      alarmHistoryProvider.overrideWith((ref) async => [...activeAlerts, alert('h1', machines[1], 'Pressure', 15.2, 15, AlertSeverity.WARNING, 120, acked: true)]),
      qcPendingProvider.overrideWith((ref) async => pendingQc),
      draftsProvider.overrideWith((ref) => Stream.value(const <DraftView>[])),
      openOrdersProvider.overrideWith((ref) async => openOrders),
      recentBatchesProvider.overrideWith((ref) async => [for (final p in pendingQc) p.batch]),
      shiftReportProvider.overrideWith((ref, key) async => report),
      auditProvider.overrideWith((ref, f) async => auditPage),
      usersProvider.overrideWith((ref) async => users),
    ];

Future<void> loadFonts() async {
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      loader.addFont(File(f).readAsBytes().then((b) => ByteData.view(b.buffer)));
    }
    await loader.load();
  }

  await load('Outfit', [for (final w in [400, 500, 600, 700]) 'assets/fonts/Outfit-$w.ttf']);
  final icons = '${Platform.environment['FLUTTER_ROOT'] ?? ''}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
  if (File(icons).existsSync()) await load('MaterialIcons', [icons]);
}
