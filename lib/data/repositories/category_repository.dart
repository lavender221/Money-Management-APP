import 'package:drift/drift.dart';

import '../local/database.dart';
import '../local/tables.dart';

class CategoryRepository {
  CategoryRepository(this._db);

  final AppDatabase _db;

  Stream<List<Category>> watchAll() {
    return _db.select(_db.categories).watch();
  }

  Future<Category> add({
    required String name,
    required CategoryType type,
    int? parentId,
    String? icon,
    String? color,
  }) async {
    final id = await _db.into(_db.categories).insert(
          CategoriesCompanion.insert(
            name: name,
            type: type,
            parentId: Value(parentId),
            icon: Value(icon),
            color: Value(color),
          ),
        );
    return (_db.select(_db.categories)..where((c) => c.id.equals(id)))
        .getSingle();
  }

  Future<void> update({
    required int id,
    required String name,
    int? parentId,
    String? icon,
    String? color,
  }) {
    return (_db.update(_db.categories)..where((c) => c.id.equals(id))).write(
      CategoriesCompanion(
        name: Value(name),
        parentId: Value(parentId),
        icon: Value(icon),
        color: Value(color),
      ),
    );
  }

  Future<void> delete(int id) {
    return (_db.delete(_db.categories)..where((c) => c.id.equals(id))).go();
  }
}
