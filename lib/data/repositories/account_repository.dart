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

  /// 只能改名稱跟初始餘額，類型跟分類一樣新增後不能改（避免跟已經記錄
  /// 的交易分組語意衝突）。
  Future<void> update({
    required int id,
    required String name,
    required int initialBalance,
  }) {
    return (_db.update(_db.accounts)..where((a) => a.id.equals(id))).write(
      AccountsCompanion(
        name: Value(name),
        initialBalance: Value(initialBalance),
      ),
    );
  }

  /// 帳戶不能真的刪除（交易的 accountId 是必填外鍵，刪了會留下孤兒交易），
  /// 只能封存：從 [watchAll] 的清單裡消失，但歷史交易還在、報表照樣算得到。
  Future<void> archive(int id) {
    return (_db.update(_db.accounts)..where((a) => a.id.equals(id))).write(
      const AccountsCompanion(isArchived: Value(true)),
    );
  }
}
