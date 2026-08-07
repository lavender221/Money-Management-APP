import 'package:drift/drift.dart';

import '../local/database.dart';

class TagRepository {
  TagRepository(this._db);

  final AppDatabase _db;

  Stream<List<Tag>> watchAll() {
    return _db.select(_db.tags).watch();
  }

  Future<Tag> add({required String name, String? color}) async {
    final id = await _db.into(_db.tags).insert(
          TagsCompanion.insert(name: name, color: Value(color)),
        );
    return (_db.select(_db.tags)..where((t) => t.id.equals(id))).getSingle();
  }

  Future<void> update({required int id, required String name, String? color}) {
    return (_db.update(_db.tags)..where((t) => t.id.equals(id))).write(
      TagsCompanion(name: Value(name), color: Value(color)),
    );
  }

  Future<void> delete(int id) {
    return (_db.delete(_db.tags)..where((t) => t.id.equals(id))).go();
  }
}
