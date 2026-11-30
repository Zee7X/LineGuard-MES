import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lineguard_mes/core/api/models.dart';
import 'package:lineguard_mes/core/auth/auth_controller.dart';
import 'package:lineguard_mes/core/config.dart';
import 'package:lineguard_mes/core/realtime/plant_hub.dart';
import 'package:lineguard_mes/features/qc/offline_drafts.dart';

void main() {
  group('BackoffRetryPolicy', () {
    test('grows exponentially and caps at 30 s', () {
      expect(BackoffRetryPolicy.delayFor(0, 0.5).inMilliseconds, 1000);
      expect(BackoffRetryPolicy.delayFor(3, 0.5).inMilliseconds, 8000);
      expect(BackoffRetryPolicy.delayFor(10, 0.5).inMilliseconds, 30000);
      expect(BackoffRetryPolicy.delayFor(10, 1).inMilliseconds, lessThanOrEqualTo(36000));
    });
  });

  group('AppConfig.validateServerUrl', () {
    test('accepts https and rejects plain http by default', () {
      expect(AppConfig.validateServerUrl('https://mes.plant.local:7080'), isNull);
      expect(AppConfig.validateServerUrl('http://mes.plant.local:5080'), isNotNull);
      expect(AppConfig.validateServerUrl('not a url'), isNotNull);
    });
  });

  group('Permissions mirror the server RBAC matrix', () {
    test('operator', () {
      final p = Permissions(UserRole.Operator);
      expect(p.productionFloor, isTrue);
      expect(p.qcRelease, isFalse);
      expect(p.userAdmin, isFalse);
      expect(p.auditRead, isFalse);
    });
    test('qc inspector cannot weigh but can release', () {
      final p = Permissions(UserRole.QcInspector);
      expect(p.productionFloor, isFalse);
      expect(p.qcRelease, isTrue);
    });
    test('plant manager is read-only with audit verify', () {
      final p = Permissions(UserRole.PlantManager);
      expect(p.productionFloor, isFalse);
      expect(p.auditVerify, isTrue);
      expect(p.reports, isTrue);
    });
  });

  group('DTO parsing', () {
    test('telemetry and batch', () {
      final t = Telemetry.fromJson({
        'machineId': 'm1',
        'machineCode': 'MX-01',
        'lineArea': 'L01',
        'temperatureC': 180.5,
        'pressureBar': 6,
        'conveyorSpeed': 45.1,
        'state': 'WARNING',
        'maxTempC': 200,
        'maxPressureBar': 8,
        'recordedAtUtc': '2026-11-30T03:00:00.123Z',
      });
      expect(t.state, MachineState.WARNING);
      expect(t.pressureBar, 6.0);

      final b = BatchSummary.fromJson({
        'id': 'b1',
        'orderNumber': 'PO-20261130-0001',
        'batchCode': 'LOT-20261130-L01-0001',
        'machineId': 'm1',
        'machineCode': 'MX-01',
        'lineArea': 'L01',
        'productCode': 'PP-H350',
        'productName': 'PP',
        'targetWeightKg': 500,
        'tolerancePct': 2,
        'actualWeightKg': 503.0,
        'variancePct': 0.6,
        'weighingResult': 'WITHIN_TOLERANCE',
        'status': 'PENDING_QC',
        'shiftCode': 'Shift1',
        'createdAtUtc': '2026-11-30T03:00:00Z',
        'weighedAtUtc': '2026-11-30T03:05:00Z',
        'concurrencyToken': 'c1',
      });
      expect(b.status, BatchStatus.PENDING_QC);
      expect(b.actualWeightKg, 503.0);
    });
  });

  group('Offline QC drafts', () {
    test('are encrypted at rest and decrypt for review', () async {
      final db = DraftDatabase(NativeDatabase.memory());
      final repo = DraftRepository(db, () async => List<int>.generate(32, (i) => i));
      await repo.save('batch-1', 'LOT-1', QcDraftPayload(
        phValue: 6.8, moisturePct: 0.3, viscosityCp: 1500, visualPass: true, decision: 'PASS', notes: 'secret-note', concurrencyToken: 'c1'));

      final raw = await db.select(db.qcDrafts).getSingle();
      expect(String.fromCharCodes(raw.cipherText).contains('secret-note'), isFalse);

      final drafts = await repo.watch().first;
      expect(drafts.single.payload.notes, 'secret-note');
      expect(drafts.single.payload.phValue, 6.8);

      // Wrong key: authentication fails and the draft is discarded rather than trusted.
      final other = DraftRepository(db, () async => List<int>.filled(32, 7));
      expect(await other.watch().first, isEmpty);
      await db.close();
    });
  });
}
