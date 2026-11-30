// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'offline_drafts.dart';

// ignore_for_file: type=lint
class $QcDraftsTable extends QcDrafts with TableInfo<$QcDraftsTable, QcDraft> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $QcDraftsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _batchIdMeta = const VerificationMeta(
    'batchId',
  );
  @override
  late final GeneratedColumn<String> batchId = GeneratedColumn<String>(
    'batch_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _batchLabelMeta = const VerificationMeta(
    'batchLabel',
  );
  @override
  late final GeneratedColumn<String> batchLabel = GeneratedColumn<String>(
    'batch_label',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nonceMeta = const VerificationMeta('nonce');
  @override
  late final GeneratedColumn<Uint8List> nonce = GeneratedColumn<Uint8List>(
    'nonce',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cipherTextMeta = const VerificationMeta(
    'cipherText',
  );
  @override
  late final GeneratedColumn<Uint8List> cipherText = GeneratedColumn<Uint8List>(
    'cipher_text',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lastErrorMeta = const VerificationMeta(
    'lastError',
  );
  @override
  late final GeneratedColumn<String> lastError = GeneratedColumn<String>(
    'last_error',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    batchId,
    batchLabel,
    nonce,
    cipherText,
    createdAt,
    lastError,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'qc_drafts';
  @override
  VerificationContext validateIntegrity(
    Insertable<QcDraft> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('batch_id')) {
      context.handle(
        _batchIdMeta,
        batchId.isAcceptableOrUnknown(data['batch_id']!, _batchIdMeta),
      );
    } else if (isInserting) {
      context.missing(_batchIdMeta);
    }
    if (data.containsKey('batch_label')) {
      context.handle(
        _batchLabelMeta,
        batchLabel.isAcceptableOrUnknown(data['batch_label']!, _batchLabelMeta),
      );
    } else if (isInserting) {
      context.missing(_batchLabelMeta);
    }
    if (data.containsKey('nonce')) {
      context.handle(
        _nonceMeta,
        nonce.isAcceptableOrUnknown(data['nonce']!, _nonceMeta),
      );
    } else if (isInserting) {
      context.missing(_nonceMeta);
    }
    if (data.containsKey('cipher_text')) {
      context.handle(
        _cipherTextMeta,
        cipherText.isAcceptableOrUnknown(data['cipher_text']!, _cipherTextMeta),
      );
    } else if (isInserting) {
      context.missing(_cipherTextMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('last_error')) {
      context.handle(
        _lastErrorMeta,
        lastError.isAcceptableOrUnknown(data['last_error']!, _lastErrorMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  QcDraft map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return QcDraft(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      batchId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}batch_id'],
      )!,
      batchLabel: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}batch_label'],
      )!,
      nonce: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}nonce'],
      )!,
      cipherText: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}cipher_text'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      lastError: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_error'],
      ),
    );
  }

  @override
  $QcDraftsTable createAlias(String alias) {
    return $QcDraftsTable(attachedDatabase, alias);
  }
}

class QcDraft extends DataClass implements Insertable<QcDraft> {
  final String id;
  final String batchId;
  final String batchLabel;
  final Uint8List nonce;
  final Uint8List cipherText;
  final DateTime createdAt;
  final String? lastError;
  const QcDraft({
    required this.id,
    required this.batchId,
    required this.batchLabel,
    required this.nonce,
    required this.cipherText,
    required this.createdAt,
    this.lastError,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['batch_id'] = Variable<String>(batchId);
    map['batch_label'] = Variable<String>(batchLabel);
    map['nonce'] = Variable<Uint8List>(nonce);
    map['cipher_text'] = Variable<Uint8List>(cipherText);
    map['created_at'] = Variable<DateTime>(createdAt);
    if (!nullToAbsent || lastError != null) {
      map['last_error'] = Variable<String>(lastError);
    }
    return map;
  }

  QcDraftsCompanion toCompanion(bool nullToAbsent) {
    return QcDraftsCompanion(
      id: Value(id),
      batchId: Value(batchId),
      batchLabel: Value(batchLabel),
      nonce: Value(nonce),
      cipherText: Value(cipherText),
      createdAt: Value(createdAt),
      lastError: lastError == null && nullToAbsent
          ? const Value.absent()
          : Value(lastError),
    );
  }

  factory QcDraft.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return QcDraft(
      id: serializer.fromJson<String>(json['id']),
      batchId: serializer.fromJson<String>(json['batchId']),
      batchLabel: serializer.fromJson<String>(json['batchLabel']),
      nonce: serializer.fromJson<Uint8List>(json['nonce']),
      cipherText: serializer.fromJson<Uint8List>(json['cipherText']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      lastError: serializer.fromJson<String?>(json['lastError']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'batchId': serializer.toJson<String>(batchId),
      'batchLabel': serializer.toJson<String>(batchLabel),
      'nonce': serializer.toJson<Uint8List>(nonce),
      'cipherText': serializer.toJson<Uint8List>(cipherText),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'lastError': serializer.toJson<String?>(lastError),
    };
  }

  QcDraft copyWith({
    String? id,
    String? batchId,
    String? batchLabel,
    Uint8List? nonce,
    Uint8List? cipherText,
    DateTime? createdAt,
    Value<String?> lastError = const Value.absent(),
  }) => QcDraft(
    id: id ?? this.id,
    batchId: batchId ?? this.batchId,
    batchLabel: batchLabel ?? this.batchLabel,
    nonce: nonce ?? this.nonce,
    cipherText: cipherText ?? this.cipherText,
    createdAt: createdAt ?? this.createdAt,
    lastError: lastError.present ? lastError.value : this.lastError,
  );
  QcDraft copyWithCompanion(QcDraftsCompanion data) {
    return QcDraft(
      id: data.id.present ? data.id.value : this.id,
      batchId: data.batchId.present ? data.batchId.value : this.batchId,
      batchLabel: data.batchLabel.present
          ? data.batchLabel.value
          : this.batchLabel,
      nonce: data.nonce.present ? data.nonce.value : this.nonce,
      cipherText: data.cipherText.present
          ? data.cipherText.value
          : this.cipherText,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      lastError: data.lastError.present ? data.lastError.value : this.lastError,
    );
  }

  @override
  String toString() {
    return (StringBuffer('QcDraft(')
          ..write('id: $id, ')
          ..write('batchId: $batchId, ')
          ..write('batchLabel: $batchLabel, ')
          ..write('nonce: $nonce, ')
          ..write('cipherText: $cipherText, ')
          ..write('createdAt: $createdAt, ')
          ..write('lastError: $lastError')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    batchId,
    batchLabel,
    $driftBlobEquality.hash(nonce),
    $driftBlobEquality.hash(cipherText),
    createdAt,
    lastError,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is QcDraft &&
          other.id == this.id &&
          other.batchId == this.batchId &&
          other.batchLabel == this.batchLabel &&
          $driftBlobEquality.equals(other.nonce, this.nonce) &&
          $driftBlobEquality.equals(other.cipherText, this.cipherText) &&
          other.createdAt == this.createdAt &&
          other.lastError == this.lastError);
}

class QcDraftsCompanion extends UpdateCompanion<QcDraft> {
  final Value<String> id;
  final Value<String> batchId;
  final Value<String> batchLabel;
  final Value<Uint8List> nonce;
  final Value<Uint8List> cipherText;
  final Value<DateTime> createdAt;
  final Value<String?> lastError;
  final Value<int> rowid;
  const QcDraftsCompanion({
    this.id = const Value.absent(),
    this.batchId = const Value.absent(),
    this.batchLabel = const Value.absent(),
    this.nonce = const Value.absent(),
    this.cipherText = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.lastError = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  QcDraftsCompanion.insert({
    required String id,
    required String batchId,
    required String batchLabel,
    required Uint8List nonce,
    required Uint8List cipherText,
    required DateTime createdAt,
    this.lastError = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       batchId = Value(batchId),
       batchLabel = Value(batchLabel),
       nonce = Value(nonce),
       cipherText = Value(cipherText),
       createdAt = Value(createdAt);
  static Insertable<QcDraft> custom({
    Expression<String>? id,
    Expression<String>? batchId,
    Expression<String>? batchLabel,
    Expression<Uint8List>? nonce,
    Expression<Uint8List>? cipherText,
    Expression<DateTime>? createdAt,
    Expression<String>? lastError,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (batchId != null) 'batch_id': batchId,
      if (batchLabel != null) 'batch_label': batchLabel,
      if (nonce != null) 'nonce': nonce,
      if (cipherText != null) 'cipher_text': cipherText,
      if (createdAt != null) 'created_at': createdAt,
      if (lastError != null) 'last_error': lastError,
      if (rowid != null) 'rowid': rowid,
    });
  }

  QcDraftsCompanion copyWith({
    Value<String>? id,
    Value<String>? batchId,
    Value<String>? batchLabel,
    Value<Uint8List>? nonce,
    Value<Uint8List>? cipherText,
    Value<DateTime>? createdAt,
    Value<String?>? lastError,
    Value<int>? rowid,
  }) {
    return QcDraftsCompanion(
      id: id ?? this.id,
      batchId: batchId ?? this.batchId,
      batchLabel: batchLabel ?? this.batchLabel,
      nonce: nonce ?? this.nonce,
      cipherText: cipherText ?? this.cipherText,
      createdAt: createdAt ?? this.createdAt,
      lastError: lastError ?? this.lastError,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (batchId.present) {
      map['batch_id'] = Variable<String>(batchId.value);
    }
    if (batchLabel.present) {
      map['batch_label'] = Variable<String>(batchLabel.value);
    }
    if (nonce.present) {
      map['nonce'] = Variable<Uint8List>(nonce.value);
    }
    if (cipherText.present) {
      map['cipher_text'] = Variable<Uint8List>(cipherText.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (lastError.present) {
      map['last_error'] = Variable<String>(lastError.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('QcDraftsCompanion(')
          ..write('id: $id, ')
          ..write('batchId: $batchId, ')
          ..write('batchLabel: $batchLabel, ')
          ..write('nonce: $nonce, ')
          ..write('cipherText: $cipherText, ')
          ..write('createdAt: $createdAt, ')
          ..write('lastError: $lastError, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$DraftDatabase extends GeneratedDatabase {
  _$DraftDatabase(QueryExecutor e) : super(e);
  $DraftDatabaseManager get managers => $DraftDatabaseManager(this);
  late final $QcDraftsTable qcDrafts = $QcDraftsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [qcDrafts];
}

typedef $$QcDraftsTableCreateCompanionBuilder = QcDraftsCompanion Function({
  required String id,
  required String batchId,
  required String batchLabel,
  required Uint8List nonce,
  required Uint8List cipherText,
  required DateTime createdAt,
  Value<String?> lastError,
  Value<int> rowid,
});
typedef $$QcDraftsTableUpdateCompanionBuilder = QcDraftsCompanion Function({
  Value<String> id,
  Value<String> batchId,
  Value<String> batchLabel,
  Value<Uint8List> nonce,
  Value<Uint8List> cipherText,
  Value<DateTime> createdAt,
  Value<String?> lastError,
  Value<int> rowid,
});

class $$QcDraftsTableFilterComposer
    extends Composer<_$DraftDatabase, $QcDraftsTable> {
  $$QcDraftsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get batchId => $composableBuilder(
    column: $table.batchId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get batchLabel => $composableBuilder(
    column: $table.batchLabel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get nonce => $composableBuilder(
    column: $table.nonce,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get cipherText => $composableBuilder(
    column: $table.cipherText,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnFilters(column),
  );
}

class $$QcDraftsTableOrderingComposer
    extends Composer<_$DraftDatabase, $QcDraftsTable> {
  $$QcDraftsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get batchId => $composableBuilder(
    column: $table.batchId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get batchLabel => $composableBuilder(
    column: $table.batchLabel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get nonce => $composableBuilder(
    column: $table.nonce,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get cipherText => $composableBuilder(
    column: $table.cipherText,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$QcDraftsTableAnnotationComposer
    extends Composer<_$DraftDatabase, $QcDraftsTable> {
  $$QcDraftsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get batchId =>
      $composableBuilder(column: $table.batchId, builder: (column) => column);

  GeneratedColumn<String> get batchLabel => $composableBuilder(
    column: $table.batchLabel,
    builder: (column) => column,
  );

  GeneratedColumn<Uint8List> get nonce =>
      $composableBuilder(column: $table.nonce, builder: (column) => column);

  GeneratedColumn<Uint8List> get cipherText => $composableBuilder(
    column: $table.cipherText,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get lastError =>
      $composableBuilder(column: $table.lastError, builder: (column) => column);
}

class $$QcDraftsTableTableManager
    extends
        RootTableManager<
          _$DraftDatabase,
          $QcDraftsTable,
          QcDraft,
          $$QcDraftsTableFilterComposer,
          $$QcDraftsTableOrderingComposer,
          $$QcDraftsTableAnnotationComposer,
          $$QcDraftsTableCreateCompanionBuilder,
          $$QcDraftsTableUpdateCompanionBuilder,
          (QcDraft, BaseReferences<_$DraftDatabase, $QcDraftsTable, QcDraft>),
          QcDraft,
          PrefetchHooks Function()
        > {
  $$QcDraftsTableTableManager(_$DraftDatabase db, $QcDraftsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$QcDraftsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$QcDraftsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$QcDraftsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> batchId = const Value.absent(),
                Value<String> batchLabel = const Value.absent(),
                Value<Uint8List> nonce = const Value.absent(),
                Value<Uint8List> cipherText = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => QcDraftsCompanion(
                id: id,
                batchId: batchId,
                batchLabel: batchLabel,
                nonce: nonce,
                cipherText: cipherText,
                createdAt: createdAt,
                lastError: lastError,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String batchId,
                required String batchLabel,
                required Uint8List nonce,
                required Uint8List cipherText,
                required DateTime createdAt,
                Value<String?> lastError = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => QcDraftsCompanion.insert(
                id: id,
                batchId: batchId,
                batchLabel: batchLabel,
                nonce: nonce,
                cipherText: cipherText,
                createdAt: createdAt,
                lastError: lastError,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$QcDraftsTable, QcDraft>(table),
                  BaseReferences<_$DraftDatabase, $QcDraftsTable, QcDraft>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$QcDraftsTableProcessedTableManager =
    ProcessedTableManager<
      _$DraftDatabase,
      $QcDraftsTable,
      QcDraft,
      $$QcDraftsTableFilterComposer,
      $$QcDraftsTableOrderingComposer,
      $$QcDraftsTableAnnotationComposer,
      $$QcDraftsTableCreateCompanionBuilder,
      $$QcDraftsTableUpdateCompanionBuilder,
      (QcDraft, BaseReferences<_$DraftDatabase, $QcDraftsTable, QcDraft>),
      QcDraft,
      PrefetchHooks Function()
    >;

class $DraftDatabaseManager {
  final _$DraftDatabase _db;
  $DraftDatabaseManager(this._db);
  $$QcDraftsTableTableManager get qcDrafts =>
      $$QcDraftsTableTableManager(_db, _db.qcDrafts);
}
