import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:sqflite_ffi/sqflite_ffi.dart';

import 'domain.dart';

class LocalStore {
  LocalStore(this.database);
  final Database database;
  static const maxBackupBytes = 20 * 1024 * 1024;

  static Future<LocalStore> open({String? path}) async {
    if (path == null) {
      final support = await getApplicationSupportDirectory();
      final directory = Directory(
        '${support.path}${Platform.pathSeparator}yusriva',
      );
      await directory.create(recursive: true);
      path = '${directory.path}${Platform.pathSeparator}yusriva.sqlite';
    }
    final db = await sqfliteDatabaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onConfigure: (db) async {
          await db.rawQuery('PRAGMA busy_timeout = 5000');
        },
        onCreate: (db, _) async {
          await db.execute(
            'CREATE TABLE workspace (id INTEGER PRIMARY KEY CHECK(id = 1), snapshot TEXT NOT NULL)',
          );
        },
      ),
    );
    return LocalStore(db);
  }

  Future<Workspace> load() => _read(database);

  Future<Workspace> _read(DatabaseExecutor executor) async {
    final rows = await executor.query(
      'workspace',
      columns: ['snapshot'],
      where: 'id = 1',
    );
    if (rows.isEmpty) return Workspace();
    return Workspace.fromJson(
      jsonDecode(rows.single['snapshot'] as String) as Record,
    );
  }

  Future<Workspace> change(Workspace Function(Workspace) update) =>
      database.transaction((txn) async {
        final old = await _read(txn);
        final updated = update(old);
        if (!identical(old, updated)) {
          final snapshot = jsonEncode(updated.toJson());
          await txn.insert('workspace', {
            'id': 1,
            'snapshot': snapshot,
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
        return updated;
      });

  Future<Uint8List> exportBackup() async {
    final state = await load();
    final bytes = utf8.encode(jsonEncode(state.toJson()));
    if (bytes.length > maxBackupBytes) {
      throw const FileSystemException('Backup size');
    }
    return bytes;
  }

  static Workspace decodeBackup(Uint8List bytes) {
    if (bytes.length > maxBackupBytes) {
      throw const FormatException('Backup size');
    }
    return Workspace.fromJson(jsonDecode(utf8.decode(bytes)) as Record);
  }

  Future<Workspace> restore(Workspace incoming) =>
      change((old) => incoming.copy(generation: old.generation + 1));
}
