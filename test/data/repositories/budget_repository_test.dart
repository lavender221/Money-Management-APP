import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_management_app/data/local/database.dart';
import 'package:money_management_app/data/local/tables.dart';
import 'package:money_management_app/data/repositories/budget_repository.dart';
import 'package:money_management_app/data/repositories/category_repository.dart';

void main() {
  late AppDatabase db;
  late CategoryRepository categoryRepo;
  late BudgetRepository budgetRepo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    categoryRepo = CategoryRepository(db);
    budgetRepo = BudgetRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('add() persists a monthly budget for a category', () async {
    final category = await categoryRepo.add(name: '飲食', type: CategoryType.expense);

    await budgetRepo.add(
      categoryId: category.id,
      yearMonth: '2026-08',
      limitAmount: 500000,
    );

    final budgets = await budgetRepo.watchAll().first;

    expect(budgets, hasLength(1));
    expect(budgets.single.categoryId, category.id);
    expect(budgets.single.yearMonth, '2026-08');
    expect(budgets.single.limitAmount, 500000);
  });
}
