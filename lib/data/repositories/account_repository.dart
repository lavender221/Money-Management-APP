import 'package:drift/drift.dart';

import '../local/database.dart';
import '../local/tables.dart';

class AccountRepository {
  AccountRepository(this._db);

  final AppDatabase _db;

  Stream<List<Account>> watchAll() {
    return (_db.select(_db.accounts)
          ..where((a) => a.isArchived.equals(false)))
        .watch();
  }

  Future<Account> add({
    required String name,
    required AccountType type,
    int initialBalance = 0,
    String currency = 'TWD',
  }) async {
    final id = await _db.into(_db.accounts).insert(
          AccountsCompanion.insert(
            name: name,
            type: type,
            initialBalance: Value(initialBalance),
            currency: Value(currency),
          ),
        );
    return (_db.select(_db.accounts)..where((a) => a.id.equals(id)))
        .getSingle();
  }
}
