import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/storage/secure_store.dart';

part 'offline_drafts.g.dart';

/// Offline QC drafts (NFR "Offline Queue"). The inspection payload is AES-256-GCM encrypted with a key kept in the
/// OS keystore; only non-sensitive labels are stored in clear text for the list view.
class QcDrafts extends Table {
  TextColumn get id => text()();
  TextColumn get batchId => text()();
  TextColumn get batchLabel => text()();
  BlobColumn get nonce => blob()();
  BlobColumn get cipherText => blob()();
  DateTimeColumn get createdAt => dateTime()();
  TextColumn get lastError => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DriftDatabase(tables: [QcDrafts])
class DraftDatabase extends _$DraftDatabase {
  DraftDatabase([QueryExecutor? executor]) : super(executor ??
            driftDatabase(
              name: 'lineguard_qc_drafts',
              // Web build (GitHub Pages): SQLite compiled to WASM, files shipped in web/.
              web: DriftWebOptions(sqlite3Wasm: Uri.parse('sqlite3.wasm'), driftWorker: Uri.parse('drift_worker.js')),
            ));

  @override
  int get schemaVersion => 1;
}

class QcDraftPayload {
  QcDraftPayload({
    required this.phValue,
    required this.moisturePct,
    required this.viscosityCp,
    required this.visualPass,
    required this.decision,
    required this.notes,
    required this.concurrencyToken,
  });

  final double? phValue;
  final double? moisturePct;
  final double? viscosityCp;
  final bool visualPass;
  final String decision;
  final String? notes;
  final String? concurrencyToken;

  Map<String, dynamic> toJson() => {
        'phValue': phValue,
        'moisturePct': moisturePct,
        'viscosityCp': viscosityCp,
        'visualPass': visualPass,
        'decision': decision,
        'notes': notes,
        'concurrencyToken': concurrencyToken,
      };

  factory QcDraftPayload.fromJson(Map<String, dynamic> j) => QcDraftPayload(
        phValue: (j['phValue'] as num?)?.toDouble(),
        moisturePct: (j['moisturePct'] as num?)?.toDouble(),
        viscosityCp: (j['viscosityCp'] as num?)?.toDouble(),
        visualPass: j['visualPass'] as bool,
        decision: j['decision'] as String,
        notes: j['notes'] as String?,
        concurrencyToken: j['concurrencyToken'] as String?,
      );
}

class DraftView {
  DraftView(this.id, this.batchId, this.batchLabel, this.createdAt, this.payload, this.lastError);
  final String id;
  final String batchId;
  final String batchLabel;
  final DateTime createdAt;
  final QcDraftPayload payload;
  final String? lastError;
}

class DraftRepository {
  DraftRepository(this._db, this._keyLoader);
  final DraftDatabase _db;
  final Future<List<int>> Function() _keyLoader;
  final _algorithm = AesGcm.with256bits();

  Future<SecretKey> _key() async => SecretKey(await _keyLoader());

  Future<void> save(String batchId, String label, QcDraftPayload payload) async {
    final box = await _algorithm.encrypt(utf8.encode(jsonEncode(payload.toJson())), secretKey: await _key());
    await _db.into(_db.qcDrafts).insertOnConflictUpdate(QcDraftsCompanion.insert(
          id: const Uuid().v4(),
          batchId: batchId,
          batchLabel: label,
          nonce: Uint8List.fromList(box.nonce),
          cipherText: Uint8List.fromList([...box.cipherText, ...box.mac.bytes]),
          createdAt: DateTime.now().toUtc(),
        ));
  }

  Stream<List<DraftView>> watch() => _db.select(_db.qcDrafts).watch().asyncMap((rows) async {
        final key = await _key();
        final out = <DraftView>[];
        for (final r in rows) {
          try {
            final macStart = r.cipherText.length - 16;
            final clear = await _algorithm.decrypt(
              SecretBox(r.cipherText.sublist(0, macStart), nonce: r.nonce, mac: Mac(r.cipherText.sublist(macStart))),
              secretKey: key,
            );
            out.add(DraftView(r.id, r.batchId, r.batchLabel, r.createdAt,
                QcDraftPayload.fromJson(jsonDecode(utf8.decode(clear)) as Map<String, dynamic>), r.lastError));
          } on SecretBoxAuthenticationError {
            // Tampered or key lost: never surface unverified data.
            await delete(r.id);
          }
        }
        return out;
      });

  Future<void> markError(String id, String error) =>
      (_db.update(_db.qcDrafts)..where((t) => t.id.equals(id))).write(QcDraftsCompanion(lastError: Value(error)));

  Future<void> delete(String id) => (_db.delete(_db.qcDrafts)..where((t) => t.id.equals(id))).go();
}

final draftDatabaseProvider = Provider<DraftDatabase>((ref) {
  final db = DraftDatabase();
  ref.onDispose(db.close);
  return db;
});

final draftRepositoryProvider = Provider<DraftRepository>(
    (ref) => DraftRepository(ref.watch(draftDatabaseProvider), ref.read(secureStoreProvider).draftEncryptionKey));

final draftsProvider = StreamProvider<List<DraftView>>((ref) => ref.watch(draftRepositoryProvider).watch());
