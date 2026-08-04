import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_management_app/data/local/database.dart';
import 'package:money_management_app/data/local/tables.dart';
import 'package:money_management_app/data/repositories/account_repository.dart';
import 'package:money_management_app/data/repositories/transaction_repository.dart';

void main() {
  late AppDatabase db;
  late AccountRepository accountRepo;
  late TransactionRepository transactionRepo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    accountRepo = AccountRepository(db);
    transactionRepo = TransactionRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('add() persists a transaction in cents and watchAll() emits it', () async {
    final account = await accountRepo.add(name: '現金', type: AccountType.cash);

    await transactionRepo.add(
      accountId: account.id,
      type: TransactionType.expense,
      amount: 12300,
      date: DateTime(2026, 8, 4),
    );

    final transactions = await transactionRepo.watchAll().first;

    expect(transactions, hasLength(1));
    expect(transactions.single.amount, 12300);
    expect(transactions.single.accountId, account.id);
    expect(transactions.single.categoryId, isNull);
  });

  test('watchAll() orders newest date first', () async {
    final account = await accountRepo.add(name: '現金', type: AccountType.cash);

    await transactionRepo.add(
      accountId: account.id,
      type: TransactionType.expense,
      amount: 100,
      date: DateTime(2026, 8, 1),
    );
    await transactionRepo.add(
      accountId: account.id,
      type: TransactionType.expense,
      amount: 200,
      date: DateTime(2026, 8, 3),
    );

    final transactions = await transactionRepo.watchAll().first;

    expect(transactions.map((t) => t.amount), [200, 100]);
  });

  test('update() overwrites fields, including clearing categoryId', () async {
    final account = await accountRepo.add(name: '現金', type: AccountType.cash);
    final id = await transactionRepo.add(
      accountId: account.id,
      type: TransactionType.expense,
      amount: 100,
      date: DateTime(2026, 8, 1),
      categoryId: 999,
    );

    await transactionRepo.update(
      id: id,
      accountId: account.id,
      type: TransactionType.income,
      amount: 500,
      date: DateTime(2026, 8, 2),
      categoryId: null,
    );

    final transaction = (await transactionRepo.watchAll().first).single;
    expect(transaction.type, TransactionType.income);
    expect(transaction.amount, 500);
    expect(transaction.categoryId, isNull);
  });

  test('update() sets toAccountId for a transfer', () async {
    final source = await accountRepo.add(name: '現金', type: AccountType.cash);
    final destination = await accountRepo.add(name: '銀行', type: AccountType.bank);
    final id = await transactionRepo.add(
      accountId: source.id,
      type: TransactionType.expense,
      amount: 100,
      date: DateTime(2026, 8, 1),
    );

    await transactionRepo.update(
      id: id,
      accountId: source.id,
      toAccountId: destination.id,
      type: TransactionType.transfer,
      amount: 100,
      date: DateTime(2026, 8, 1),
    );

    final transaction = (await transactionRepo.watchAll().first).single;
    expect(transaction.type, TransactionType.transfer);
    expect(transaction.toAccountId, destination.id);
  });

  test('delete() removes the transaction', () async {
    final account = await accountRepo.add(name: '現金', type: AccountType.cash);
    final id = await transactionRepo.add(
      accountId: account.id,
      type: TransactionType.expense,
      amount: 100,
      date: DateTime(2026, 8, 1),
    );

    await transactionRepo.delete(id);

    final transactions = await transactionRepo.watchAll().first;
    expect(transactions, isEmpty);
  });
}
