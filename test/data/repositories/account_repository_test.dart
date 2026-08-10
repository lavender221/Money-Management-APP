import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_management_app/data/local/database.dart';
import 'package:money_management_app/data/local/tables.dart';
import 'package:money_management_app/data/repositories/account_repository.dart';

void main() {
  late AppDatabase db;
  late AccountRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = AccountRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('add() persists an account and watchAll() emits it', () async {
    await repo.add(name: '現金', type: AccountType.cash);

    final accounts = await repo.watchAll().first;

    expect(accounts, hasLength(1));
    expect(accounts.single.name, '現金');
    expect(accounts.single.type, AccountType.cash);
  });

  test('update() renames an account and changes its initial balance', () async {
    final account = await repo.add(
      name: '現金',
      type: AccountType.cash,
      initialBalance: 1000,
    );

    await repo.update(id: account.id, name: '錢包', initialBalance: 2000);

    final accounts = await repo.watchAll().first;
    expect(accounts.single.name, '錢包');
    expect(accounts.single.initialBalance, 2000);
    // 類型不能改。
    expect(accounts.single.type, AccountType.cash);
  });

  test('archive() removes the account from watchAll()', () async {
    final account = await repo.add(name: '現金', type: AccountType.cash);

    await repo.archive(account.id);

    final accounts = await repo.watchAll().first;
    expect(accounts, isEmpty);
  });
}
