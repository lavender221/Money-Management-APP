import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/money_format.dart';
import '../../data/local/database.dart';
import '../../data/local/tables.dart';
import '../../data/providers.dart';
import 'transaction_form_screen.dart';

class TransactionListScreen extends ConsumerWidget {
  const TransactionListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transactionsAsync = ref.watch(transactionListProvider);
    final accounts = ref.watch(accountListProvider).valueOrNull ?? const [];
    final categories = ref.watch(categoryListProvider).valueOrNull ?? const [];

    return Scaffold(
      appBar: AppBar(title: const Text('記帳')),
      body: transactionsAsync.when(
        data: (transactions) {
          if (transactions.isEmpty) {
            return const Center(child: Text('還沒有任何交易，點右下角「+」新增一筆'));
          }
          return ListView.builder(
            itemCount: transactions.length,
            itemBuilder: (context, index) {
              final transaction = transactions[index];
              return _TransactionTile(
                transaction: transaction,
                accountName: _findAccountName(accounts, transaction.accountId),
                toAccountName: transaction.toAccountId == null
                    ? null
                    : _findAccountName(accounts, transaction.toAccountId!),
                categoryName: _findCategoryName(categories, transaction.categoryId),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => TransactionFormScreen(existing: transaction),
                  ),
                ),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(child: Text('讀取失敗：$error')),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const TransactionFormScreen()),
        ),
        tooltip: '新增交易',
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _TransactionTile extends StatelessWidget {
  const _TransactionTile({
    required this.transaction,
    required this.accountName,
    required this.toAccountName,
    required this.categoryName,
    required this.onTap,
  });

  final TransactionEntry transaction;
  final String accountName;
  final String? toAccountName;
  final String? categoryName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isTransfer = transaction.type == TransactionType.transfer;
    final subtitleParts = <String>[
      isTransfer ? '$accountName → ${toAccountName ?? '？'}' : accountName,
      ?categoryName,
      _formatDate(transaction.date),
    ];

    final color = switch (transaction.type) {
      TransactionType.income => Colors.green,
      TransactionType.expense => Colors.red,
      TransactionType.transfer => Colors.grey.shade700,
    };
    final sign = switch (transaction.type) {
      TransactionType.income => '+',
      TransactionType.expense => '-',
      TransactionType.transfer => '',
    };

    return ListTile(
      title: Text(subtitleParts.first),
      subtitle: Text(subtitleParts.skip(1).join(' · ')),
      trailing: Text(
        '$sign${formatCentsAsYuan(transaction.amount)} 元',
        style: TextStyle(color: color, fontWeight: FontWeight.bold),
      ),
      onTap: onTap,
    );
  }
}

String _findAccountName(List<Account> accounts, int id) {
  for (final account in accounts) {
    if (account.id == id) return account.name;
  }
  return '未知帳戶';
}

String? _findCategoryName(List<Category> categories, int? id) {
  if (id == null) return null;
  for (final category in categories) {
    if (category.id == id) return category.name;
  }
  return null;
}

String _formatDate(DateTime date) {
  return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}
