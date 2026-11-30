// Renders the main screens with sample data to PNG files for visual review.
// Skipped unless SCREENSHOTS_DIR is set:
//   SCREENSHOTS_DIR=build/screenshots flutter test test/screenshot_test.dart
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:lineguard_mes/core/api/models.dart';
import 'package:lineguard_mes/core/auth/auth_controller.dart';
import 'package:lineguard_mes/core/realtime/live_data.dart';
import 'package:lineguard_mes/core/realtime/plant_hub.dart';
import 'package:lineguard_mes/core/storage/secure_store.dart';
import 'package:lineguard_mes/features/dashboard/dashboard_page.dart';
import 'package:lineguard_mes/features/login/login_page.dart';
import 'package:lineguard_mes/features/qc/offline_drafts.dart';
import 'package:lineguard_mes/features/qc/qc_page.dart';
import 'package:lineguard_mes/features/weighing/weighing_page.dart';
import 'package:lineguard_mes/ui/home_shell.dart';
import 'package:lineguard_mes/ui/theme.dart';
import 'package:material_ui/material_ui.dart';

final _dir = Platform.environment['SCREENSHOTS_DIR'];
final _now = DateTime.now().toUtc();

final _user = SessionUser(id: 'u1', employeeId: 'SPV001', fullName: 'Rizick Supervisor', role: UserRole.Supervisor, shift: ShiftCode.Shift1);

Machine _m(String id, String code, String name, String line, double maxT, double maxP, MachineState s) => Machine(
    id: id, code: code, name: name, lineArea: line, maxTempC: maxT, maxPressureBar: maxP, idealCycleTimeSec: 1800, status: s, concurrencyToken: 'c');

final _machines = [
  _m('m1', 'MX-01', 'Polymer Reactor R-101', 'L01', 200, 8, MachineState.WARNING),
  _m('m2', 'MX-02', 'Extruder EX-102', 'L01', 240, 15, MachineState.RUNNING),
  _m('m3', 'MX-03', 'Pasteurizer PS-201', 'L02', 80, 4, MachineState.RUNNING),
  _m('m4', 'MX-04', 'Filling Line FL-202', 'L02', 35, 3, MachineState.STOPPED),
];

Telemetry _t(Machine m, double temp, double p, double speed, DateTime at) => Telemetry(
    machineId: m.id, machineCode: m.code, lineArea: m.lineArea, temperatureC: temp, pressureBar: p, conveyorSpeed: speed,
    state: m.status, maxTempC: m.maxTempC, maxPressureBar: m.maxPressureBar, recordedAtUtc: at);

final _latest = {
  'm1': _t(_machines[0], 206.4, 6.12, 44.8, _now),
  'm2': _t(_machines[1], 221.3, 12.2, 60.4, _now),
  'm3': _t(_machines[2], 72.1, 3.03, 30.2, _now),
  'm4': _t(_machines[3], 20.5, 0.6, 0, _now),
};

List<Telemetry> _series(Machine m) {
  final r = Random(m.id.hashCode);
  return [
    for (var i = 0; i < 60; i++)
      _t(m, m.maxTempC * (0.9 + 0.07 * sin(i / 9) + 0.01 * r.nextDouble()) + (i > 40 ? (i - 40) * 0.6 : 0),
          m.maxPressureBar * (0.75 + 0.05 * cos(i / 7) + 0.02 * r.nextDouble()), 45, _now.subtract(Duration(seconds: 60 - i))),
  ];
}

AlertEvent _alert(String id, Machine m, String metric, double v, double max, AlertSeverity s, int minutesAgo) => AlertEvent(
    id: id, machineId: m.id, machineCode: m.code, lineArea: m.lineArea, metricName: metric, recordedValue: v, thresholdValue: max,
    severity: s, createdAtUtc: _now.subtract(Duration(minutes: minutesAgo)), acknowledgedAtUtc: null, acknowledgementNotes: null);

class _FakeAuth extends AuthController {
  @override
  AuthState build() => SignedIn(_user);
}

class _FakeMachines extends MachinesNotifier {
  @override
  Future<List<MachineOverview>> build() async => [
        MachineOverview(_machines[0], _latest['m1'], 2, false),
        MachineOverview(_machines[1], _latest['m2'], 0, false),
        MachineOverview(_machines[2], _latest['m3'], 0, false),
        MachineOverview(_machines[3], _latest['m4'], 0, true),
      ];
}

class _FakeAlerts extends ActiveAlertsNotifier {
  @override
  Future<List<AlertEvent>> build() async => [
        _alert('a1', _machines[0], 'Temperature', 212.6, 200, AlertSeverity.CRITICAL, 3),
        _alert('a2', _machines[0], 'Temperature', 204.1, 200, AlertSeverity.WARNING, 6),
        _alert('a3', _machines[3], 'Pressure', 3.4, 3, AlertSeverity.WARNING, 22),
      ];
}

class _FakeWindow extends TelemetryWindowNotifier {
  @override
  Map<String, List<Telemetry>> build() => {for (final m in _machines) m.id: _series(m)};
  @override
  Future<void> preload(String machineId) async {}
}

Oee _oee(Machine m, double a, double p, double q, int total, int good) => Oee(
    machineId: m.id, machineCode: m.code, availability: a, performance: p, quality: q, oee: a * p * q, totalOutput: total, goodOutput: good, downtimeSec: (1 - a) * 28800);

BatchSummary _batch(String id, Machine m, String order, String? lot, double target, double? actual, BatchStatus st, int minutesAgo) => BatchSummary(
    id: id, orderNumber: order, batchCode: lot, machineId: m.id, machineCode: m.code, lineArea: m.lineArea, productCode: 'PP-H350',
    productName: 'Polypropylene Homopolymer H350', targetWeightKg: target, tolerancePct: 2, actualWeightKg: actual,
    variancePct: actual == null ? null : (actual - target) / target * 100, weighingResult: actual == null ? null : 'WITHIN_TOLERANCE',
    status: st, createdAtUtc: _now.subtract(Duration(minutes: minutesAgo + 10)), weighedAtUtc: actual == null ? null : _now.subtract(Duration(minutes: minutesAgo)), concurrencyToken: 'c');

final _pendingQc = [
  QcPending(_batch('b1', _machines[0], 'PO-20261130-0007', 'LOT-20261130-L01-0004', 500, 503.2, BatchStatus.PENDING_QC, 12),
      QcInspection(id: 'q1', batchId: 'b1', decision: QcDecision.PENDING, concurrencyToken: 'c')),
  QcPending(_batch('b2', _machines[2], 'PO-20261130-0008', 'LOT-20261130-L02-0002', 250, 248.9, BatchStatus.PENDING_QC, 25),
      QcInspection(id: 'q2', batchId: 'b2', decision: QcDecision.PENDING, concurrencyToken: 'c')),
  QcPending(_batch('b3', _machines[1], 'PO-20261130-0005', 'LOT-20261130-L01-0003', 400, 404.0, BatchStatus.HOLD, 55),
      QcInspection(id: 'q3', batchId: 'b3', decision: QcDecision.HOLD, concurrencyToken: 'c')),
];

class _FakeScale extends ScaleNotifier {
  @override
  Map<String, ScaleReading> build() => {'m1': ScaleReading('m1', 'L01', 498.7, true, _now)};
}

class _MemoryStore extends SecureStore {
  @override
  Future<String?> readRefreshToken() async => null;
  @override
  Future<String?> readServerUrl() async => 'https://lineguard-api-9bgq.onrender.com';
  @override
  Future<String> deviceId() async => 'shot';
}

Future<void> _loadFonts() async {
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      loader.addFont(File(f).readAsBytes().then((b) => ByteData.view(b.buffer)));
    }
    await loader.load();
  }

  await load('Outfit', [for (final w in [400, 500, 600, 700]) 'assets/fonts/Outfit-$w.ttf']);
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '';
  await load('MaterialIcons', ['$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
}

Future<void> _shot(WidgetTester tester, Widget app, Size size, String name) async {
  final key = GlobalKey();
  await tester.binding.setSurfaceSize(size);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  await tester.pumpWidget(RepaintBoundary(key: key, child: app));
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
  await tester.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('$_dir/$name.png')..createSync(recursive: true);
    await file.writeAsBytes(bytes!.buffer.asUint8List());
  });
}

void main() {
  final skip = _dir == null ? 'SCREENSHOTS_DIR not set' : null;

  List<Override> overrides() => [
        secureStoreProvider.overrideWithValue(_MemoryStore()),
        authControllerProvider.overrideWith(_FakeAuth.new),
        plantHubProvider.overrideWithValue(null),
        hubStatusProvider.overrideWith((ref) => Stream.value(HubStatus.connected)),
        machinesProvider.overrideWith(_FakeMachines.new),
        activeAlertsProvider.overrideWith(_FakeAlerts.new),
        telemetryWindowProvider.overrideWith(_FakeWindow.new),
        qcPendingProvider.overrideWith((ref) async => _pendingQc),
        draftsProvider.overrideWith((ref) => Stream.value(const <DraftView>[])),
        openOrdersProvider.overrideWith((ref) async => [
              _batch('o1', _machines[0], 'PO-20261130-0009', null, 500, null, BatchStatus.PENDING_WEIGHING, 2),
              _batch('o2', _machines[2], 'PO-20261130-0010', null, 250, null, BatchStatus.PENDING_WEIGHING, 1),
            ]),
        recentBatchesProvider.overrideWith((ref) async => [for (final p in _pendingQc) p.batch]),
        scaleProvider.overrideWith(_FakeScale.new),
        oeeProvider.overrideWith((ref) => Stream.value([
              _oee(_machines[0], 0.93, 0.82, 0.96, 6, 5),
              _oee(_machines[1], 0.97, 0.88, 1.0, 8, 8),
              _oee(_machines[2], 0.99, 0.91, 0.95, 12, 11),
              _oee(_machines[3], 0.71, 0.64, 0.9, 10, 9),
            ])),
      ];

  Widget app(Widget home) => ProviderScope(
        overrides: overrides(),
        child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: home),
      );

  testWidgets('screenshots', (tester) async {
    await tester.runAsync(_loadFonts);
    await _shot(tester, app(const HomeShell()), const Size(1440, 1000), 'dashboard-desktop');
    await _shot(tester, app(const HomeShell()), const Size(1024, 1366), 'dashboard-tablet');
    await _shot(tester, app(const HomeShell()), const Size(390, 1500), 'dashboard-phone');
    await _shot(tester, app(const LoginPage()), const Size(1440, 900), 'login-desktop');
    await _shot(tester, app(const LoginPage()), const Size(390, 844), 'login-phone');
    Widget page(Widget body) => app(Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: body)));
    await _shot(tester, page(const QcPage()), const Size(1194, 834), 'qc-tablet');
    await _shot(tester, page(const QcPage()), const Size(390, 844), 'qc-phone');
    await _shot(tester, page(const WeighingPage()), const Size(1280, 800), 'weighing-desktop');
  }, skip: skip != null);
}
