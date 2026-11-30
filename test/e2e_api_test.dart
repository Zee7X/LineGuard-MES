// Contract test against a running LineGuard backend. Skipped unless LINEGUARD_E2E_URL and
// LINEGUARD_E2E_PASSWORD are set, e.g.:
//   LINEGUARD_E2E_URL=http://127.0.0.1:5080 LINEGUARD_E2E_PASSWORD=... flutter test test/e2e_api_test.dart
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lineguard_mes/core/api/api_client.dart';
import 'package:lineguard_mes/core/api/lineguard_api.dart';
import 'package:lineguard_mes/core/api/models.dart';
import 'package:lineguard_mes/core/realtime/plant_hub.dart';
import 'package:lineguard_mes/core/storage/secure_store.dart';

final _url = Platform.environment['LINEGUARD_E2E_URL'];
final _password = Platform.environment['LINEGUARD_E2E_PASSWORD'] ?? '';

class _Session {
  _Session(this.api, this.tokens);
  final LineGuardApi api;
  final TokenHolder tokens;
}

Future<_Session> _login(String employeeId, ShiftCode? shift) async {
  final dio = Dio(BaseOptions(baseUrl: _url!, contentType: Headers.jsonContentType));
  final tokens = TokenHolder(SecureStore());
  dio.interceptors.add(InterceptorsWrapper(onRequest: (o, h) {
    if (tokens.accessToken != null) o.headers['Authorization'] = 'Bearer ${tokens.accessToken}';
    h.next(o);
  }));
  final api = LineGuardApi(dio);
  final auth = await api.login(employeeId, _password, shift, 'e2e-test');
  tokens.accessToken = auth.accessToken;
  tokens.accessTokenExpiresAtUtc = auth.accessTokenExpiresAtUtc;
  return _Session(api, tokens);
}

void main() {
  final skip = _url == null ? 'LINEGUARD_E2E_URL not set' : null;

  test('end-to-end shop-floor flow through the client API layer', () async {
    final spv = await _login('SPV001', ShiftCode.Shift1);
    final opr = await _login('OPR001', ShiftCode.Shift1);
    final qc = await _login('QC001', null);

    final machines = await opr.api.machines();
    expect(machines, isNotEmpty);
    final m = machines.first.machine;

    // Real-time: hub connects with the JWT and streams telemetry.
    final hub = PlantHubClient(_url!, opr.tokens, () async => opr.tokens.accessToken!);
    final firstTelemetry = hub.telemetry.stream.first.timeout(const Duration(seconds: 15));
    await hub.start();
    expect((await firstTelemetry).machineCode, isNotEmpty);
    expect(hub.status, HubStatus.connected);

    final products = await spv.api.products();
    final order = await spv.api.createBatch(m.id, products.first.code, 250, 2);
    expect(order.status, BatchStatus.PENDING_WEIGHING);

    await opr.api.placeLoad(m.id, weightKg: 251);
    final stable = await hub.scale.stream
        .firstWhere((r) => r.machineId == m.id && r.isStable && r.weightKg == 251)
        .timeout(const Duration(seconds: 10));
    expect(stable.isStable, isTrue);

    final captured = await opr.api.captureWeight(order);
    expect(captured.batchCode, startsWith('LOT-'));
    expect(captured.status, BatchStatus.PENDING_QC);

    // Out of tolerance → ApiException with server-computed variance; supervisor co-signs.
    final order2 = await spv.api.createBatch(m.id, products.first.code, 250, 2);
    await opr.api.placeLoad(m.id, weightKg: 270);
    await Future<void>.delayed(const Duration(milliseconds: 2500));
    try {
      await opr.api.captureWeight(order2);
      fail('expected OUT_OF_TOLERANCE');
    } on ApiException catch (e) {
      expect(e.code, 'OUT_OF_TOLERANCE');
      expect(e.extensions['variancePct'], 8);
    }
    final coSign = await opr.api.sign(_password, SignaturePurpose.WEIGHT_OVERRIDE, employeeId: 'SPV001');
    expect(coSign.signerRole, UserRole.Supervisor);
    final overridden = await opr.api.captureWeight(order2, overrideSignature: coSign.token, overrideReason: 'Density variation approved');
    expect(overridden.weighingResult, 'OUT_OF_TOLERANCE_OVERRIDDEN');

    // QC queue + signed release.
    final pending = await qc.api.qcPending();
    final item = pending.firstWhere((p) => p.batch.id == captured.id);
    final sig = await qc.api.sign(_password, SignaturePurpose.QC_DECISION);
    final released = await qc.api.inspect(captured.id, {
      'phValue': 7.0,
      'moisturePct': 0.2,
      'viscosityCp': 1200,
      'visualPass': true,
      'decision': 'PASS',
      'notes': 'ok',
      'signatureToken': sig.token,
      'concurrencyToken': item.inspection.concurrencyToken,
    });
    expect(released.batch.status, BatchStatus.PASS);

    // RBAC surfaces as a typed error.
    try {
      await opr.api.users();
      fail('expected 403');
    } on ApiException catch (e) {
      expect(e.statusCode, 403);
    }

    final pm = await _login('PM001', null);
    final report = await pm.api.shiftReport();
    expect(report.oee, isNotEmpty);
    final pdf = await pm.api.exportShiftReport('pdf');
    expect(String.fromCharCodes(pdf.take(4)), '%PDF');
    final chain = await pm.api.verifyAuditChain();
    expect(chain.isValid, isTrue);
    final audit = await pm.api.auditLogs(entityName: 'ProductionBatch');
    expect(audit.items, isNotEmpty);

    await hub.dispose();
  }, skip: skip, timeout: const Timeout(Duration(minutes: 2)));
}
