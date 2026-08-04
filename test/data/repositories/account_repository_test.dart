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
}
