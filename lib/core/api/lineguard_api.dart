import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api_client.dart';
import 'models.dart';

/// Typed wrapper over the LineGuard REST API (v1). All errors surface as [ApiException].
class LineGuardApi {
  LineGuardApi(this._dio);
  final Dio _dio;

  Future<T> _call<T>(Future<T> Function() f) async {
    try {
      return await f();
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  Future<Map<String, dynamic>> _get(String path, [Map<String, dynamic>? query]) =>
      _call(() async => (await _dio.get<Map<String, dynamic>>(path, queryParameters: _clean(query))).data!);

  Future<List<dynamic>> _getList(String path, [Map<String, dynamic>? query]) =>
      _call(() async => (await _dio.get<List<dynamic>>(path, queryParameters: _clean(query))).data!);

  Future<Map<String, dynamic>> _post(String path, [Object? body]) =>
      _call(() async => (await _dio.post<Map<String, dynamic>>(path, data: body ?? {})).data ?? {});

  Future<void> _postVoid(String path, [Object? body]) => _call(() => _dio.post<void>(path, data: body ?? {}));

  static Map<String, dynamic>? _clean(Map<String, dynamic>? q) => q == null ? null : (Map.of(q)..removeWhere((_, v) => v == null));

  // ---------- Auth ----------
  Future<AuthResponse> login(String employeeId, String password, ShiftCode? shift, String deviceId) async =>
      AuthResponse.fromJson(await _post('/api/v1/auth/login',
          {'employeeId': employeeId, 'password': password, 'shift': shift?.name, 'deviceId': deviceId}));

  Future<void> logout(String refreshToken) => _postVoid('/api/v1/auth/logout', {'refreshToken': refreshToken});

  Future<SignatureResult> sign(String password, SignaturePurpose purpose, {String? employeeId}) async =>
      SignatureResult.fromJson(await _post('/api/v1/auth/verify-signature',
          {'password': password, 'purpose': purpose.name, 'employeeId': ?employeeId}));

  // ---------- Machines ----------
  Future<List<MachineOverview>> machines() async =>
      (await _getList('/api/v1/machines')).map((e) => MachineOverview.fromJson(e as Map<String, dynamic>)).toList();

  Future<List<Telemetry>> telemetry(String machineId, {int minutes = 1}) async =>
      (await _getList('/api/v1/machines/$machineId/telemetry', {'minutes': minutes}))
          .map((e) => Telemetry.fromJson(e as Map<String, dynamic>))
          .toList();

  Future<ScaleReading> scale(String machineId) async => ScaleReading.fromJson(await _get('/api/v1/machines/$machineId/scale'));

  Future<List<Oee>> oeeAll({ShiftCode? shift, String? date}) async =>
      (await _getList('/api/v1/machines/oee', {'shift': shift?.name, 'date': date}))
          .map((e) => Oee.fromJson(e as Map<String, dynamic>))
          .toList();

  Future<Machine> updateThresholds(Machine m, double maxTemp, double maxPressure, double cycle, String signatureToken) async =>
      Machine.fromJson(await _call(() async => (await _dio.put<Map<String, dynamic>>('/api/v1/machines/${m.id}/thresholds', data: {
            'maxTempC': maxTemp,
            'maxPressureBar': maxPressure,
            'idealCycleTimeSec': cycle,
            'signatureToken': signatureToken,
            'concurrencyToken': m.concurrencyToken,
          }))
              .data!));

  // ---------- Simulator ----------
  Future<void> injectAnomaly(String machineId, AnomalyScenario scenario) =>
      _postVoid('/api/v1/simulator/inject-anomaly', {'machineId': machineId, 'scenario': scenario.name});

  Future<ScaleReading> placeLoad(String machineId, {String? batchId, double? weightKg}) async =>
      ScaleReading.fromJson(await _post('/api/v1/simulator/scale/place-load',
          {'machineId': machineId, 'batchId': ?batchId, 'weightKg': ?weightKg}));

  Future<void> clearLoad(String machineId) => _postVoid('/api/v1/simulator/scale/$machineId/clear');

  // ---------- Batches ----------
  Future<List<Product>> products() async =>
      (await _getList('/api/v1/products')).map((e) => Product.fromJson(e as Map<String, dynamic>)).toList();

  Future<List<BatchSummary>> batches({BatchStatus? status, String? machineId, int take = 100}) async =>
      (await _getList('/api/v1/batches', {'status': status?.name, 'machineId': machineId, 'take': take}))
          .map((e) => BatchSummary.fromJson(e as Map<String, dynamic>))
          .toList();

  Future<BatchSummary> createBatch(String machineId, String productCode, double targetKg, double tolerancePct) async =>
      BatchSummary.fromJson(await _post('/api/v1/batches',
          {'machineId': machineId, 'productCode': productCode, 'targetWeightKg': targetKg, 'tolerancePct': tolerancePct}));

  Future<BatchSummary> captureWeight(BatchSummary b, {String? overrideSignature, String? overrideReason}) async =>
      BatchSummary.fromJson(await _post('/api/v1/batches/${b.id}/capture-weight', {
        'concurrencyToken': b.concurrencyToken,
        if (overrideSignature != null) 'override': {'signatureToken': overrideSignature, 'reason': overrideReason},
      }));

  Future<void> cancelBatch(String id) => _call(() => _dio.delete<void>('/api/v1/batches/$id'));

  // ---------- Downtime & alerts ----------
  Future<List<Downtime>> downtimes({bool? open, int take = 100}) async =>
      (await _getList('/api/v1/downtimes', {'open': open, 'take': take}))
          .map((e) => Downtime.fromJson(e as Map<String, dynamic>))
          .toList();

  Future<Downtime> resolveDowntime(String id, DowntimeReason reason, String notes) async =>
      Downtime.fromJson(await _post('/api/v1/downtimes/$id/resolve', {'reasonCategory': reason.name, 'notes': notes}));

  Future<List<AlertEvent>> alerts({bool? unacknowledged, int take = 100}) async =>
      (await _getList('/api/v1/alerts', {'unacknowledged': unacknowledged, 'take': take}))
          .map((e) => AlertEvent.fromJson(e as Map<String, dynamic>))
          .toList();

  Future<AlertEvent> acknowledgeAlert(String id, String notes) async =>
      AlertEvent.fromJson(await _post('/api/v1/alerts/$id/acknowledge', {'notes': notes}));

  // ---------- QC ----------
  Future<List<QcPending>> qcPending() async =>
      (await _getList('/api/v1/qc/pending')).map((e) => QcPending.fromJson(e as Map<String, dynamic>)).toList();

  Future<QcPending> inspect(String batchId, Map<String, dynamic> body) async =>
      QcPending.fromJson(await _post('/api/v1/qc/$batchId/inspect', body));

  // ---------- Reports & audit ----------
  Future<ShiftReport> shiftReport({ShiftCode? shift, String? date}) async =>
      ShiftReport.fromJson(await _get('/api/v1/reports/shift', {'shift': shift?.name, 'date': date}));

  Future<Uint8List> exportShiftReport(String format, {ShiftCode? shift, String? date}) => _call(() async =>
      Uint8List.fromList((await _dio.get<List<int>>('/api/v1/reports/shift/export',
              queryParameters: _clean({'format': format, 'shift': shift?.name, 'date': date}),
              options: Options(responseType: ResponseType.bytes)))
          .data!));

  Future<AuditPage> auditLogs({String? entityName, String? userId, String? action, DateTime? fromUtc, DateTime? toUtc, int page = 1}) async =>
      AuditPage.fromJson(await _get('/api/v1/audit-logs', {
        'entityName': entityName,
        'userId': userId,
        'action': action,
        'fromUtc': fromUtc?.toUtc().toIso8601String(),
        'toUtc': toUtc?.toUtc().toIso8601String(),
        'page': page,
        'pageSize': 50,
      }));

  Future<ChainVerification> verifyAuditChain() async => ChainVerification.fromJson(await _get('/api/v1/audit-logs/verify'));

  // ---------- Users ----------
  Future<List<UserAccount>> users() async =>
      (await _getList('/api/v1/users')).map((e) => UserAccount.fromJson(e as Map<String, dynamic>)).toList();

  Future<UserAccount> createUser(String employeeId, String fullName, String password, UserRole role) async =>
      UserAccount.fromJson(await _post('/api/v1/users',
          {'employeeId': employeeId, 'fullName': fullName, 'password': password, 'role': role.name}));

  Future<UserAccount> updateUser(String id, String fullName, UserRole role, bool isActive) async => UserAccount.fromJson(
      await _call(() async => (await _dio.put<Map<String, dynamic>>('/api/v1/users/$id',
              data: {'fullName': fullName, 'role': role.name, 'isActive': isActive}))
          .data!));

  Future<void> resetPassword(String id, String newPassword) =>
      _postVoid('/api/v1/users/$id/reset-password', {'newPassword': newPassword});

  Future<void> unlockUser(String id) => _postVoid('/api/v1/users/$id/unlock');
}

final apiProvider = Provider<LineGuardApi>((ref) => LineGuardApi(ref.watch(dioProvider)));
