// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $StoredProjectsTable extends StoredProjects
    with TableInfo<$StoredProjectsTable, StoredProject> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StoredProjectsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _customerMeta =
      const VerificationMeta('customer');
  @override
  late final GeneratedColumn<String> customer = GeneratedColumn<String>(
      'customer', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _updatedAtMsMeta =
      const VerificationMeta('updatedAtMs');
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
      'updated_at_ms', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _payloadMeta =
      const VerificationMeta('payload');
  @override
  late final GeneratedColumn<String> payload = GeneratedColumn<String>(
      'payload', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [id, customer, updatedAtMs, payload];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'stored_projects';
  @override
  VerificationContext validateIntegrity(Insertable<StoredProject> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('customer')) {
      context.handle(_customerMeta,
          customer.isAcceptableOrUnknown(data['customer']!, _customerMeta));
    } else if (isInserting) {
      context.missing(_customerMeta);
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
          _updatedAtMsMeta,
          updatedAtMs.isAcceptableOrUnknown(
              data['updated_at_ms']!, _updatedAtMsMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    if (data.containsKey('payload')) {
      context.handle(_payloadMeta,
          payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta));
    } else if (isInserting) {
      context.missing(_payloadMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  StoredProject map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StoredProject(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      customer: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}customer'])!,
      updatedAtMs: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}updated_at_ms'])!,
      payload: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}payload'])!,
    );
  }

  @override
  $StoredProjectsTable createAlias(String alias) {
    return $StoredProjectsTable(attachedDatabase, alias);
  }
}

class StoredProject extends DataClass implements Insertable<StoredProject> {
  final String id;
  final String customer;
  final int updatedAtMs;
  final String payload;
  const StoredProject(
      {required this.id,
      required this.customer,
      required this.updatedAtMs,
      required this.payload});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['customer'] = Variable<String>(customer);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    map['payload'] = Variable<String>(payload);
    return map;
  }

  StoredProjectsCompanion toCompanion(bool nullToAbsent) {
    return StoredProjectsCompanion(
      id: Value(id),
      customer: Value(customer),
      updatedAtMs: Value(updatedAtMs),
      payload: Value(payload),
    );
  }

  factory StoredProject.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StoredProject(
      id: serializer.fromJson<String>(json['id']),
      customer: serializer.fromJson<String>(json['customer']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
      payload: serializer.fromJson<String>(json['payload']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'customer': serializer.toJson<String>(customer),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
      'payload': serializer.toJson<String>(payload),
    };
  }

  StoredProject copyWith(
          {String? id, String? customer, int? updatedAtMs, String? payload}) =>
      StoredProject(
        id: id ?? this.id,
        customer: customer ?? this.customer,
        updatedAtMs: updatedAtMs ?? this.updatedAtMs,
        payload: payload ?? this.payload,
      );
  StoredProject copyWithCompanion(StoredProjectsCompanion data) {
    return StoredProject(
      id: data.id.present ? data.id.value : this.id,
      customer: data.customer.present ? data.customer.value : this.customer,
      updatedAtMs:
          data.updatedAtMs.present ? data.updatedAtMs.value : this.updatedAtMs,
      payload: data.payload.present ? data.payload.value : this.payload,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StoredProject(')
          ..write('id: $id, ')
          ..write('customer: $customer, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('payload: $payload')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, customer, updatedAtMs, payload);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StoredProject &&
          other.id == this.id &&
          other.customer == this.customer &&
          other.updatedAtMs == this.updatedAtMs &&
          other.payload == this.payload);
}

class StoredProjectsCompanion extends UpdateCompanion<StoredProject> {
  final Value<String> id;
  final Value<String> customer;
  final Value<int> updatedAtMs;
  final Value<String> payload;
  final Value<int> rowid;
  const StoredProjectsCompanion({
    this.id = const Value.absent(),
    this.customer = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.payload = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StoredProjectsCompanion.insert({
    required String id,
    required String customer,
    required int updatedAtMs,
    required String payload,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        customer = Value(customer),
        updatedAtMs = Value(updatedAtMs),
        payload = Value(payload);
  static Insertable<StoredProject> custom({
    Expression<String>? id,
    Expression<String>? customer,
    Expression<int>? updatedAtMs,
    Expression<String>? payload,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (customer != null) 'customer': customer,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (payload != null) 'payload': payload,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StoredProjectsCompanion copyWith(
      {Value<String>? id,
      Value<String>? customer,
      Value<int>? updatedAtMs,
      Value<String>? payload,
      Value<int>? rowid}) {
    return StoredProjectsCompanion(
      id: id ?? this.id,
      customer: customer ?? this.customer,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      payload: payload ?? this.payload,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (customer.present) {
      map['customer'] = Variable<String>(customer.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StoredProjectsCompanion(')
          ..write('id: $id, ')
          ..write('customer: $customer, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('payload: $payload, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $StoredProjectsTable storedProjects = $StoredProjectsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [storedProjects];
}

typedef $$StoredProjectsTableCreateCompanionBuilder = StoredProjectsCompanion
    Function({
  required String id,
  required String customer,
  required int updatedAtMs,
  required String payload,
  Value<int> rowid,
});
typedef $$StoredProjectsTableUpdateCompanionBuilder = StoredProjectsCompanion
    Function({
  Value<String> id,
  Value<String> customer,
  Value<int> updatedAtMs,
  Value<String> payload,
  Value<int> rowid,
});

class $$StoredProjectsTableFilterComposer
    extends Composer<_$AppDatabase, $StoredProjectsTable> {
  $$StoredProjectsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get customer => $composableBuilder(
      column: $table.customer, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
      column: $table.updatedAtMs, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get payload => $composableBuilder(
      column: $table.payload, builder: (column) => ColumnFilters(column));
}

class $$StoredProjectsTableOrderingComposer
    extends Composer<_$AppDatabase, $StoredProjectsTable> {
  $$StoredProjectsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get customer => $composableBuilder(
      column: $table.customer, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
      column: $table.updatedAtMs, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get payload => $composableBuilder(
      column: $table.payload, builder: (column) => ColumnOrderings(column));
}

class $$StoredProjectsTableAnnotationComposer
    extends Composer<_$AppDatabase, $StoredProjectsTable> {
  $$StoredProjectsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get customer =>
      $composableBuilder(column: $table.customer, builder: (column) => column);

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
      column: $table.updatedAtMs, builder: (column) => column);

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);
}

class $$StoredProjectsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $StoredProjectsTable,
    StoredProject,
    $$StoredProjectsTableFilterComposer,
    $$StoredProjectsTableOrderingComposer,
    $$StoredProjectsTableAnnotationComposer,
    $$StoredProjectsTableCreateCompanionBuilder,
    $$StoredProjectsTableUpdateCompanionBuilder,
    (
      StoredProject,
      BaseReferences<_$AppDatabase, $StoredProjectsTable, StoredProject>
    ),
    StoredProject,
    PrefetchHooks Function()> {
  $$StoredProjectsTableTableManager(
      _$AppDatabase db, $StoredProjectsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StoredProjectsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$StoredProjectsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$StoredProjectsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> customer = const Value.absent(),
            Value<int> updatedAtMs = const Value.absent(),
            Value<String> payload = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              StoredProjectsCompanion(
            id: id,
            customer: customer,
            updatedAtMs: updatedAtMs,
            payload: payload,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String customer,
            required int updatedAtMs,
            required String payload,
            Value<int> rowid = const Value.absent(),
          }) =>
              StoredProjectsCompanion.insert(
            id: id,
            customer: customer,
            updatedAtMs: updatedAtMs,
            payload: payload,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$StoredProjectsTable, StoredProject>(table),
                    BaseReferences<_$AppDatabase, $StoredProjectsTable,
                        StoredProject>(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$StoredProjectsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $StoredProjectsTable,
    StoredProject,
    $$StoredProjectsTableFilterComposer,
    $$StoredProjectsTableOrderingComposer,
    $$StoredProjectsTableAnnotationComposer,
    $$StoredProjectsTableCreateCompanionBuilder,
    $$StoredProjectsTableUpdateCompanionBuilder,
    (
      StoredProject,
      BaseReferences<_$AppDatabase, $StoredProjectsTable, StoredProject>
    ),
    StoredProject,
    PrefetchHooks Function()>;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$StoredProjectsTableTableManager get storedProjects =>
      $$StoredProjectsTableTableManager(_db, _db.storedProjects);
}
