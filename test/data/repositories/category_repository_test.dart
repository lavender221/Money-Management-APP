import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_management_app/data/local/database.dart';
import 'package:money_management_app/data/local/tables.dart';
import 'package:money_management_app/data/repositories/category_repository.dart';

void main() {
  late AppDatabase db;
  late CategoryRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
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
}
