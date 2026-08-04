import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_management_app/data/local/database.dart';
import 'package:money_management_app/data/local/tables.dart';
import 'package:money_management_app/data/repositories/account_repository.dart';
import 'package:money_management_app/data/repositories/tag_repository.dart';
import 'package:money_management_app/data/repositories/transaction_repository.dart';
import 'package:money_management_app/data/repositories/transaction_tag_repository.dart';

void main() {
  late AppDatabase db;
  late AccountRepository accountRepo;
  late TransactionRepository transactionRepo;
  late TagRepository tagRepo;
  late TransactionTagRepository transactionTagRepo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    accountRepo = AccountRepository(db);
    transactionRepo = TransactionRepository(db);
    tagRepo = TagRepository(db);
    transactionTagRepo = TransactionTagRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('add() links a tag to a transaction', () async {
    final account = await accountRepo.add(name: '現金', type: AccountType.cash);
    final transactionId = await transactionRepo.add(
      accountId: account.id,
      type: TransactionType.expense,
      amount: 100,
      date: DateTime(2026, 8, 4),
    );
    final tag = await tagRepo.add(name: '旅遊');

    await transactionTagRepo.add(transactionId: transactionId, tagId: tag.id);

    final links = await transactionTagRepo.watchAll().first;

    expect(links, hasLength(1));
    expect(links.single.transactionId, transactionId);
    expect(links.single.tagId, tag.id);
  });

  test('add() twice for the same pair does not throw (insertOrIgnore)', () async {
    final account = await accountRepo.add(name: '現金', type: AccountType.cash);
    final transactionId = await transactionRepo.add(
      accountId: account.id,
      type: TransactionType.expense,
      amount: 100,
      date: DateTime(2026, 8, 4),
    );
    final tag = await tagRepo.add(name: '旅遊');

    await transactionTagRepo.add(transactionId: transactionId, tagId: tag.id);
    await transactionTagRepo.add(transactionId: transactionId, tagId: tag.id);

    final links = await transactionTagRepo.watchAll().first;
    expect(links, hasLength(1));
  });
}
