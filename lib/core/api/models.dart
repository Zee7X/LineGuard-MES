// ignore_for_file: constant_identifier_names
// DTOs mirroring the LineGuard API contracts. Enums travel as strings.

DateTime _date(Object? v) => DateTime.parse(v as String).toUtc();
DateTime? _dateOrNull(Object? v) => v == null ? null : _date(v);
double _num(Object? v) => (v as num).toDouble();
double? _numOrNull(Object? v) => v == null ? null : (v as num).toDouble();

enum UserRole { Operator, QcInspector, Supervisor, PlantManager, Admin }

enum ShiftCode { Shift1, Shift2, Shift3 }

enum MachineState { RUNNING, IDLE, WARNING, FAULT, STOPPED, MAINTENANCE }

enum BatchStatus { PENDING_WEIGHING, PENDING_QC, PASS, HOLD, REJECT, CANCELLED }

enum QcDecision { PENDING, PASS, HOLD, REJECT }

enum DowntimeReason { MECHANICAL, ELECTRICAL, MATERIAL_SHORTAGE, CHANGEOVER, CLEANING_CIP, QUALITY_ISSUE }

enum AlertSeverity { WARNING, CRITICAL }

enum SignaturePurpose { WEIGHT_OVERRIDE, QC_DECISION, MASTER_DATA_CHANGE, SESSION_UNLOCK }

enum AnomalyScenario { OVERHEAT, PRESSURE_SPIKE, EMERGENCY_STOP, CLEAR }

T _enum<T extends Enum>(List<T> values, Object? v) => values.byName(v as String);
T? _enumOrNull<T extends Enum>(List<T> values, Object? v) => v == null ? null : values.byName(v as String);

extension ShiftLabel on ShiftCode {
  String get label => switch (this) {
        ShiftCode.Shift1 => 'Shift 1 (07:00-15:00)',
        ShiftCode.Shift2 => 'Shift 2 (15:00-23:00)',
        ShiftCode.Shift3 => 'Shift 3 (23:00-07:00)',
      };
  int get number => index + 1;
}

extension RoleLabel on UserRole {
  String get label => switch (this) {
        UserRole.Operator => 'Operator',
        UserRole.QcInspector => 'QC Inspector',
        UserRole.Supervisor => 'Supervisor',
        UserRole.PlantManager => 'Plant Manager',
        UserRole.Admin => 'Admin',
      };
}

class SessionUser {
  SessionUser({required this.id, required this.employeeId, required this.fullName, required this.role, this.shift});
  final String id;
  final String employeeId;
  final String fullName;
  final UserRole role;
  final ShiftCode? shift;

  factory SessionUser.fromJson(Map<String, dynamic> j) => SessionUser(
        id: j['id'] as String,
        employeeId: j['employeeId'] as String,
        fullName: j['fullName'] as String,
        role: _enum(UserRole.values, j['role']),
        shift: _enumOrNull(ShiftCode.values, j['shift']),
      );
}

class AuthResponse {
  AuthResponse(this.accessToken, this.accessTokenExpiresAtUtc, this.refreshToken, this.user);
  final String accessToken;
  final DateTime accessTokenExpiresAtUtc;
  final String refreshToken;
  final SessionUser user;

  factory AuthResponse.fromJson(Map<String, dynamic> j) => AuthResponse(
        j['accessToken'] as String,
        _date(j['accessTokenExpiresAtUtc']),
        j['refreshToken'] as String,
        SessionUser.fromJson(j['user'] as Map<String, dynamic>),
      );
}

class SignatureResult {
  SignatureResult(this.token, this.signerName, this.signerRole);
  final String token;
  final String signerName;
  final UserRole signerRole;

  factory SignatureResult.fromJson(Map<String, dynamic> j) =>
      SignatureResult(j['signatureToken'] as String, j['signerName'] as String, _enum(UserRole.values, j['signerRole']));
}

class Machine {
  Machine({
    required this.id,
    required this.code,
    required this.name,
    required this.lineArea,
    required this.maxTempC,
    required this.maxPressureBar,
    required this.idealCycleTimeSec,
    required this.status,
    required this.concurrencyToken,
  });
  final String id;
  final String code;
  final String name;
  final String lineArea;
  final double maxTempC;
  final double maxPressureBar;
  final double idealCycleTimeSec;
  final MachineState status;
  final String concurrencyToken;

  factory Machine.fromJson(Map<String, dynamic> j) => Machine(
        id: j['id'] as String,
        code: j['code'] as String,
        name: j['name'] as String,
        lineArea: j['lineArea'] as String,
        maxTempC: _num(j['maxTempC']),
        maxPressureBar: _num(j['maxPressureBar']),
        idealCycleTimeSec: _num(j['idealCycleTimeSec']),
        status: _enum(MachineState.values, j['status']),
        concurrencyToken: j['concurrencyToken'] as String,
      );

  Machine copyWithStatus(MachineState s) => Machine(
        id: id,
        code: code,
        name: name,
        lineArea: lineArea,
        maxTempC: maxTempC,
        maxPressureBar: maxPressureBar,
        idealCycleTimeSec: idealCycleTimeSec,
        status: s,
        concurrencyToken: concurrencyToken,
      );
}

class MachineOverview {
  MachineOverview(this.machine, this.latest, this.openAlerts, this.hasOpenDowntime);
  final Machine machine;
  final Telemetry? latest;
  final int openAlerts;
  final bool hasOpenDowntime;

  factory MachineOverview.fromJson(Map<String, dynamic> j) => MachineOverview(
        Machine.fromJson(j['machine'] as Map<String, dynamic>),
        j['latest'] == null ? null : Telemetry.fromJson(j['latest'] as Map<String, dynamic>),
        j['openAlerts'] as int,
        j['hasOpenDowntime'] as bool,
      );
}

class Telemetry {
  Telemetry({
    required this.machineId,
    required this.machineCode,
    required this.lineArea,
    required this.temperatureC,
    required this.pressureBar,
    required this.conveyorSpeed,
    required this.state,
    required this.maxTempC,
    required this.maxPressureBar,
    required this.recordedAtUtc,
  });
  final String machineId;
  final String machineCode;
  final String lineArea;
  final double temperatureC;
  final double pressureBar;
  final double conveyorSpeed;
  final MachineState state;
  final double maxTempC;
  final double maxPressureBar;
  final DateTime recordedAtUtc;

  factory Telemetry.fromJson(Map<String, dynamic> j) => Telemetry(
        machineId: j['machineId'] as String,
        machineCode: j['machineCode'] as String,
        lineArea: j['lineArea'] as String,
        temperatureC: _num(j['temperatureC']),
        pressureBar: _num(j['pressureBar']),
        conveyorSpeed: _num(j['conveyorSpeed']),
        state: _enum(MachineState.values, j['state']),
        maxTempC: _num(j['maxTempC']),
        maxPressureBar: _num(j['maxPressureBar']),
        recordedAtUtc: _date(j['recordedAtUtc']),
      );
}

class ScaleReading {
  ScaleReading(this.machineId, this.lineArea, this.weightKg, this.isStable, this.readAtUtc);
  final String machineId;
  final String lineArea;
  final double weightKg;
  final bool isStable;
  final DateTime readAtUtc;

  factory ScaleReading.fromJson(Map<String, dynamic> j) => ScaleReading(
      j['machineId'] as String, j['lineArea'] as String, _num(j['weightKg']), j['isStable'] as bool, _date(j['readAtUtc']));
}

class Oee {
  Oee({
    required this.machineId,
    required this.machineCode,
    required this.availability,
    required this.performance,
    required this.quality,
    required this.oee,
    required this.totalOutput,
    required this.goodOutput,
    required this.downtimeSec,
    this.pendingQcOutput = 0,
  });
  final String machineId;
  final String machineCode;
  final double availability;
  final double performance;
  final double quality;
  final double oee;
  final int totalOutput;
  final int goodOutput;
  final int pendingQcOutput;
  final double downtimeSec;

  factory Oee.fromJson(Map<String, dynamic> j) => Oee(
        machineId: j['machineId'] as String,
        machineCode: j['machineCode'] as String,
        availability: _num(j['availability']),
        performance: _num(j['performance']),
        quality: _num(j['quality']),
        oee: _num(j['oee']),
        totalOutput: j['totalOutput'] as int,
        goodOutput: j['goodOutput'] as int,
        pendingQcOutput: (j['pendingQcOutput'] as int?) ?? 0,
        downtimeSec: _num(j['downtimeSec']),
      );
}

class Product {
  Product(this.code, this.name, this.wipStockKg);
  final String code;
  final String name;
  final double wipStockKg;
  factory Product.fromJson(Map<String, dynamic> j) => Product(j['code'] as String, j['name'] as String, _num(j['wipStockKg']));
}

class BatchSummary {
  BatchSummary({
    required this.id,
    required this.orderNumber,
    required this.batchCode,
    required this.machineId,
    required this.machineCode,
    required this.lineArea,
    required this.productCode,
    required this.productName,
    required this.targetWeightKg,
    required this.tolerancePct,
    required this.actualWeightKg,
    required this.variancePct,
    required this.weighingResult,
    required this.status,
    required this.createdAtUtc,
    required this.weighedAtUtc,
    required this.concurrencyToken,
  });
  final String id;
  final String orderNumber;
  final String? batchCode;
  final String machineId;
  final String machineCode;
  final String lineArea;
  final String productCode;
  final String productName;
  final double targetWeightKg;
  final double tolerancePct;
  final double? actualWeightKg;
  final double? variancePct;
  final String? weighingResult;
  final BatchStatus status;
  final DateTime createdAtUtc;
  final DateTime? weighedAtUtc;
  final String concurrencyToken;

  factory BatchSummary.fromJson(Map<String, dynamic> j) => BatchSummary(
        id: j['id'] as String,
        orderNumber: j['orderNumber'] as String,
        batchCode: j['batchCode'] as String?,
        machineId: j['machineId'] as String,
        machineCode: j['machineCode'] as String,
        lineArea: j['lineArea'] as String,
        productCode: j['productCode'] as String,
        productName: j['productName'] as String,
        targetWeightKg: _num(j['targetWeightKg']),
        tolerancePct: _num(j['tolerancePct']),
        actualWeightKg: _numOrNull(j['actualWeightKg']),
        variancePct: _numOrNull(j['variancePct']),
        weighingResult: j['weighingResult'] as String?,
        status: _enum(BatchStatus.values, j['status']),
        createdAtUtc: _date(j['createdAtUtc']),
        weighedAtUtc: _dateOrNull(j['weighedAtUtc']),
        concurrencyToken: j['concurrencyToken'] as String,
      );
}

class QcInspection {
  QcInspection({required this.id, required this.batchId, required this.decision, required this.concurrencyToken, this.notes});
  final String id;
  final String batchId;
  final QcDecision decision;
  final String concurrencyToken;
  final String? notes;

  factory QcInspection.fromJson(Map<String, dynamic> j) => QcInspection(
        id: j['id'] as String,
        batchId: j['batchId'] as String,
        decision: _enum(QcDecision.values, j['decision']),
        concurrencyToken: j['concurrencyToken'] as String,
        notes: j['notes'] as String?,
      );
}

class QcPending {
  QcPending(this.batch, this.inspection);
  final BatchSummary batch;
  final QcInspection inspection;
  factory QcPending.fromJson(Map<String, dynamic> j) => QcPending(
      BatchSummary.fromJson(j['batch'] as Map<String, dynamic>), QcInspection.fromJson(j['inspection'] as Map<String, dynamic>));
}

class Downtime {
  Downtime({
    required this.id,
    required this.machineId,
    required this.machineCode,
    required this.startedAtUtc,
    required this.endedAtUtc,
    required this.triggerState,
    required this.reasonCategory,
    required this.notes,
  });
  final String id;
  final String machineId;
  final String machineCode;
  final DateTime startedAtUtc;
  final DateTime? endedAtUtc;
  final MachineState triggerState;
  final DowntimeReason? reasonCategory;
  final String? notes;

  bool get isOpen => endedAtUtc == null;
  Duration duration(DateTime nowUtc) => (endedAtUtc ?? nowUtc).difference(startedAtUtc);

  factory Downtime.fromJson(Map<String, dynamic> j) => Downtime(
        id: j['id'] as String,
        machineId: j['machineId'] as String,
        machineCode: j['machineCode'] as String,
        startedAtUtc: _date(j['startedAtUtc']),
        endedAtUtc: _dateOrNull(j['endedAtUtc']),
        triggerState: _enum(MachineState.values, j['triggerState']),
        reasonCategory: _enumOrNull(DowntimeReason.values, j['reasonCategory']),
        notes: j['notes'] as String?,
      );
}

class AlertEvent {
  AlertEvent({
    required this.id,
    required this.machineId,
    required this.machineCode,
    required this.lineArea,
    required this.metricName,
    required this.recordedValue,
    required this.thresholdValue,
    required this.severity,
    required this.createdAtUtc,
    required this.acknowledgedAtUtc,
    required this.acknowledgementNotes,
  });
  final String id;
  final String machineId;
  final String machineCode;
  final String lineArea;
  final String metricName;
  final double recordedValue;
  final double thresholdValue;
  final AlertSeverity severity;
  final DateTime createdAtUtc;
  final DateTime? acknowledgedAtUtc;
  final String? acknowledgementNotes;

  bool get isAcknowledged => acknowledgedAtUtc != null;

  factory AlertEvent.fromJson(Map<String, dynamic> j) => AlertEvent(
        id: j['id'] as String,
        machineId: j['machineId'] as String,
        machineCode: j['machineCode'] as String,
        lineArea: j['lineArea'] as String,
        metricName: j['metricName'] as String,
        recordedValue: _num(j['recordedValue']),
        thresholdValue: _num(j['thresholdValue']),
        severity: _enum(AlertSeverity.values, j['severity']),
        createdAtUtc: _date(j['createdAtUtc']),
        acknowledgedAtUtc: _dateOrNull(j['acknowledgedAtUtc']),
        acknowledgementNotes: j['acknowledgementNotes'] as String?,
      );
}

class ParetoItem {
  ParetoItem(this.reason, this.count, this.totalSec);
  final DowntimeReason? reason;
  final int count;
  final double totalSec;
  factory ParetoItem.fromJson(Map<String, dynamic> j) =>
      ParetoItem(_enumOrNull(DowntimeReason.values, j['reason']), j['count'] as int, _num(j['totalSec']));
}

class ShiftReport {
  ShiftReport({
    required this.date,
    required this.shift,
    required this.totalBatches,
    required this.totalActualWeightKg,
    required this.passCount,
    required this.holdCount,
    required this.rejectCount,
    required this.pendingQcCount,
    required this.rejectPct,
    required this.oee,
    required this.pareto,
    required this.criticalAlerts,
    required this.batches,
  });
  final String date;
  final ShiftCode shift;
  final int totalBatches;
  final double totalActualWeightKg;
  final int passCount;
  final int holdCount;
  final int rejectCount;
  final int pendingQcCount;
  final double rejectPct;
  final List<Oee> oee;
  final List<ParetoItem> pareto;
  final List<AlertEvent> criticalAlerts;
  final List<BatchSummary> batches;

  factory ShiftReport.fromJson(Map<String, dynamic> j) => ShiftReport(
        date: j['date'] as String,
        shift: _enum(ShiftCode.values, j['shift']),
        totalBatches: j['totalBatches'] as int,
        totalActualWeightKg: _num(j['totalActualWeightKg']),
        passCount: j['passCount'] as int,
        holdCount: j['holdCount'] as int,
        rejectCount: j['rejectCount'] as int,
        pendingQcCount: j['pendingQcCount'] as int,
        rejectPct: _num(j['rejectPct']),
        oee: (j['oee'] as List).map((e) => Oee.fromJson(e as Map<String, dynamic>)).toList(),
        pareto: (j['downtimePareto'] as List).map((e) => ParetoItem.fromJson(e as Map<String, dynamic>)).toList(),
        criticalAlerts: (j['criticalAlerts'] as List).map((e) => AlertEvent.fromJson(e as Map<String, dynamic>)).toList(),
        batches: (j['batches'] as List).map((e) => BatchSummary.fromJson(e as Map<String, dynamic>)).toList(),
      );
}

class AuditLog {
  AuditLog({
    required this.id,
    required this.userId,
    required this.userRole,
    required this.action,
    required this.entityName,
    required this.entityId,
    required this.oldValuesJson,
    required this.newValuesJson,
    required this.ipAddress,
    required this.deviceId,
    required this.timestampUtc,
    required this.rowHash,
  });
  final int id;
  final String? userId;
  final String userRole;
  final String action;
  final String entityName;
  final String entityId;
  final String? oldValuesJson;
  final String? newValuesJson;
  final String? ipAddress;
  final String? deviceId;
  final DateTime timestampUtc;
  final String rowHash;

  factory AuditLog.fromJson(Map<String, dynamic> j) => AuditLog(
        id: j['id'] as int,
        userId: j['userId'] as String?,
        userRole: j['userRole'] as String,
        action: j['action'] as String,
        entityName: j['entityName'] as String,
        entityId: j['entityId'] as String,
        oldValuesJson: j['oldValuesJson'] as String?,
        newValuesJson: j['newValuesJson'] as String?,
        ipAddress: j['ipAddress'] as String?,
        deviceId: j['deviceId'] as String?,
        timestampUtc: _date(j['timestampUtc']),
        rowHash: j['rowHash'] as String,
      );
}

class AuditPage {
  AuditPage(this.items, this.page, this.pageSize, this.totalCount);
  final List<AuditLog> items;
  final int page;
  final int pageSize;
  final int totalCount;
  factory AuditPage.fromJson(Map<String, dynamic> j) => AuditPage(
        (j['items'] as List).map((e) => AuditLog.fromJson(e as Map<String, dynamic>)).toList(),
        j['page'] as int,
        j['pageSize'] as int,
        j['totalCount'] as int,
      );
}

class ChainVerification {
  ChainVerification(this.isValid, this.checkedRows, this.firstBrokenId, this.reason);
  final bool isValid;
  final int checkedRows;
  final int? firstBrokenId;
  final String? reason;
  factory ChainVerification.fromJson(Map<String, dynamic> j) =>
      ChainVerification(j['isValid'] as bool, j['checkedRows'] as int, j['firstBrokenId'] as int?, j['reason'] as String?);
}

class UserAccount {
  UserAccount(this.id, this.employeeId, this.fullName, this.role, this.isActive, this.lockoutEndUtc);
  final String id;
  final String employeeId;
  final String fullName;
  final UserRole role;
  final bool isActive;
  final DateTime? lockoutEndUtc;
  factory UserAccount.fromJson(Map<String, dynamic> j) => UserAccount(j['id'] as String, j['employeeId'] as String,
      j['fullName'] as String, _enum(UserRole.values, j['role']), j['isActive'] as bool, _dateOrNull(j['lockoutEndUtc']));
}
