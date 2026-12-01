import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../models.dart';
import 'project_codec.dart';

part 'app_database.g.dart';

/// Primera migración: un proyecto por fila, con el documento completo en JSON.
class StoredProjects extends Table {
  TextColumn get id => text()();
  TextColumn get customer => text()();
  IntColumn get updatedAtMs => integer()();
  TextColumn get payload => text()();

  @override
  Set<Column> get primaryKey => {id};
}

@DriftDatabase(tables: [StoredProjects])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  AppDatabase.defaults()
      : super(
          driftDatabase(
            name: 'solarscan',
            web: DriftWebOptions(
              sqlite3Wasm: Uri.parse('sqlite3.wasm'),
              driftWorker: Uri.parse('drift_worker.js'),
            ),
          ),
        );

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (migrator) async {
          await migrator.createAll();
        },
      );

  Future<void> upsertProject(Project project) {
    return into(storedProjects).insertOnConflictUpdate(
      StoredProjectsCompanion.insert(
        id: project.id,
        customer: project.customer,
        updatedAtMs: DateTime.now().millisecondsSinceEpoch,
        payload: encodeProject(project),
      ),
    );
  }

  Future<List<Project>> loadProjects() async {
    final rows = await (select(storedProjects)
          ..orderBy([(table) => OrderingTerm.desc(table.updatedAtMs)]))
        .get();
    return [for (final row in rows) decodeProject(row.payload)];
  }
}
