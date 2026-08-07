import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'local/database.dart';
import 'repositories/account_repository.dart';
import 'repositories/budget_repository.dart';
import 'repositories/category_repository.dart';
import 'repositories/tag_repository.dart';
import 'repositories/transaction_repository.dart';
import 'repositories/transaction_tag_repository.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final accountRepositoryProvider = Provider<AccountRepository>((ref) {
  return AccountRepository(ref.watch(appDatabaseProvider));
});

final transactionRepositoryProvider = Provider<TransactionRepository>((ref) {
  return TransactionRepository(ref.watch(appDatabaseProvider));
});

final categoryRepositoryProvider = Provider<CategoryRepository>((ref) {
  return CategoryRepository(ref.watch(appDatabaseProvider));
});

final tagRepositoryProvider = Provider<TagRepository>((ref) {
  return TagRepository(ref.watch(appDatabaseProvider));
});

final budgetRepositoryProvider = Provider<BudgetRepository>((ref) {
  return BudgetRepository(ref.watch(appDatabaseProvider));
});

final transactionTagRepositoryProvider = Provider<TransactionTagRepository>((ref) {
  return TransactionTagRepository(ref.watch(appDatabaseProvider));
});

/// 即時監聽用的清單 providers，畫面直接 watch 這些即可拿到隨資料庫變動更新的清單。
final accountListProvider = StreamProvider<List<Account>>((ref) {
  return ref.watch(accountRepositoryProvider).watchAll();
});

final categoryListProvider = StreamProvider<List<Category>>((ref) {
  return ref.watch(categoryRepositoryProvider).watchAll();
});

final transactionListProvider = StreamProvider<List<TransactionEntry>>((ref) {
  return ref.watch(transactionRepositoryProvider).watchAll();
});

final tagListProvider = StreamProvider<List<Tag>>((ref) {
  return ref.watch(tagRepositoryProvider).watchAll();
});
