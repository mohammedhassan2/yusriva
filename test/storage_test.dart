import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yusriva/domain.dart';
import 'package:yusriva/storage.dart';

import 'domain_test.dart' show draft;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'SQLite persistence, serialized writes, backup validation and replacement',
    () async {
      final folder = await Directory.systemTemp.createTemp('yusriva-test-');
      addTearDown(() => folder.delete(recursive: true));
      final path = '${folder.path}${Platform.pathSeparator}work.sqlite';
      var store = await LocalStore.open(path: path);
      final now = DateTime(2026, 11, 1);
      await Future.wait([
        store.change((state) => state.saveProject(draft(), now)),
        store.change((state) => state.saveProject(draft(), now)),
      ]);
      final loaded = await store.load();
      expect(loaded.projects.length, 2);
      final item = loaded.sessions.values.first;
      await store.change(
        (state) => state.updateSession(
          item.id,
          (session) => session.log('Note', 200, now),
        ),
      );
      final bytes = await store.exportBackup();
      final decoded = LocalStore.decodeBackup(bytes);
      await store.database.close();
      store = await LocalStore.open(path: path);
      addTearDown(() => store.database.close());
      expect((await store.load()).sessions[item.id]!.percent, 200);
      final invalid = decoded.toJson()..['version'] = -1;
      expect(
        () => LocalStore.decodeBackup(utf8.encode(jsonEncode(invalid))),
        throwsFormatException,
      );
      expect((await store.load()).projects.length, 2);
      final restored = await store.restore(Workspace());
      expect(restored.projects, isEmpty);
      expect(restored.generation, 1);
      expect((await store.restore(decoded)).generation, 2);
      expect((await store.load()).sessions[item.id]!.actual, 'Note');
    },
  );
}
