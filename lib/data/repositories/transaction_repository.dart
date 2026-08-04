import 'package:drift/drift.dart';

import '../local/database.dart';
import '../local/tables.dart';

class TransactionRepository {
  TransactionRepository(this._db);

  final AppDatabase _db;

  Stream<List<TransactionEntry>> watchAll() {
    return (_db.select(_db.transactions)
          ..orderBy([(t) => OrderingTerm.desc(t.date)]))
        .watch();
  }

  Future<int> add({
    required int accountId,
    required TransactionType type,
    required int amount,
    required DateTime date,
    int? toAccountId,
    int? categoryId,
    String? note,
  }) {
    return _db.into(_db.transactions).insert(
          TransactionsCompanion.insert(
            accountId: accountId,
            toAccountId: Value(toAccountId),
            type: type,
            amount: amount,
            date: date,
            categoryId: Value(categoryId),
            note: Value(note),
          ),
        );
  }

  Future<void> update({
    required int id,
    required int accountId,
    required TransactionType type,
    required int amount,
    required DateTime date,
    int? toAccountId,
    int? categoryId,
    String? note,
  }) {
    return (_db.update(_db.transactions)..where((t) => t.id.equals(id))).write(
      TransactionsCompanion(
        accountId: Value(accountId),
        toAccountId: Value(toAccountId),
        categoryId: Value(categoryId),
        type: Value(type),
        amount: Value(amount),
        date: Value(date),
        note: Value(note),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> delete(int id) {
    return (_db.delete(_db.transactions)..where((t) => t.id.equals(id))).go();
  }
}
