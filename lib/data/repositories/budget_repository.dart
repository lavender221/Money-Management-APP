import '../local/database.dart';

class BudgetRepository {
  BudgetRepository(this._db);

  final AppDatabase _db;

  Stream<List<Budget>> watchAll() {
    return _db.select(_db.budgets).watch();
  }

  Future<Budget> add({
    required int categoryId,
    required String yearMonth,
    required int limitAmount,
  }) async {
    final id = await _db.into(_db.budgets).insert(
          BudgetsCompanion.insert(
            categoryId: categoryId,
            yearMonth: yearMonth,
            limitAmount: limitAmount,
          ),
        );
    return (_db.select(_db.budgets)..where((b) => b.id.equals(id)))
        .getSingle();
  }
}
