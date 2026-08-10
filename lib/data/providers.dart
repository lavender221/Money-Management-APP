import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'local/database.dart';
import 'local/tables.dart';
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

/// 帳戶目前餘額：初始餘額 + 該帳戶名下所有交易的增減，前端（帳戶總覽）
/// 直接讀這個算好的 Map，不用自己重算一次。用 Provider（不是
/// StreamProvider）是因為它完全是從另外兩個 provider 的資料算出來的，
/// 兩邊有資料就重算，還沒有資料就先給空 Map（畫面上會先顯示 0，帳戶/
/// 交易清單本身載入得很快，實務上感覺不到延遲）。
final accountBalancesProvider = Provider<Map<int, int>>((ref) {
  final accounts = ref.watch(accountListProvider).valueOrNull;
  final transactions = ref.watch(transactionListProvider).valueOrNull;
  if (accounts == null || transactions == null) return const {};

  final balances = {for (final a in accounts) a.id: a.initialBalance};
  for (final t in transactions) {
    switch (t.type) {
      case TransactionType.income:
        balances[t.accountId] = (balances[t.accountId] ?? 0) + t.amount;
      case TransactionType.expense:
        balances[t.accountId] = (balances[t.accountId] ?? 0) - t.amount;
      case TransactionType.transfer:
        balances[t.accountId] = (balances[t.accountId] ?? 0) - t.amount;
        final toId = t.toAccountId;
        if (toId != null) {
          balances[toId] = (balances[toId] ?? 0) + t.amount;
        }
    }
  }
  return balances;
});
