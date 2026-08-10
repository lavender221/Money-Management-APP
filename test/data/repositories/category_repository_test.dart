import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_management_app/data/local/database.dart';
import 'package:money_management_app/data/local/tables.dart';
import 'package:money_management_app/data/repositories/category_repository.dart';

void main() {
  late AppDatabase db;
  late CategoryRepository repo;

  setUp(() {
    // 這裡測的是分類 CRUD 本身，不用一開始就有預設分類干擾筆數斷言。
    db = AppDatabase(NativeDatabase.memory(), false);
    repo = CategoryRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('add() persists a top-level category', () async {
    await repo.add(name: '飲食', type: CategoryType.expense);

    final categories = await repo.watchAll().first;

    expect(categories, hasLength(1));
    expect(categories.single.name, '飲食');
    expect(categories.single.parentId, isNull);
  });

  test('add() with parentId links to a two-level hierarchy', () async {
    final parent = await repo.add(name: '飲食', type: CategoryType.expense);
    await repo.add(
      name: '早餐',
      type: CategoryType.expense,
      parentId: parent.id,
    );

    final categories = await repo.watchAll().first;
    final child = categories.firstWhere((c) => c.name == '早餐');

    expect(child.parentId, parent.id);
  });

  test('update() renames a category and can clear its parent', () async {
    final parent = await repo.add(name: '飲食', type: CategoryType.expense);
    final child = await repo.add(
      name: '早餐',
      type: CategoryType.expense,
      parentId: parent.id,
    );

    await repo.update(id: child.id, name: '午餐', parentId: null);

    final categories = await repo.watchAll().first;
    final updated = categories.firstWhere((c) => c.id == child.id);
    expect(updated.name, '午餐');
    expect(updated.parentId, isNull);
  });

  test('delete() removes the category', () async {
    final category = await repo.add(name: '飲食', type: CategoryType.expense);

    await repo.delete(category.id);

    final categories = await repo.watchAll().first;
    expect(categories, isEmpty);
  });
}
