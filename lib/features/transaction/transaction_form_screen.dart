import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/money_format.dart';
import '../../data/local/database.dart';
import '../../data/local/tables.dart';
import '../../data/providers.dart';

/// 新增/編輯交易共用同一個畫面：`existing` 為 null 代表新增。
class TransactionFormScreen extends ConsumerStatefulWidget {
  const TransactionFormScreen({super.key, this.existing});

  final TransactionEntry? existing;

  @override
  ConsumerState<TransactionFormScreen> createState() =>
      _TransactionFormScreenState();
}

class _TransactionFormScreenState extends ConsumerState<TransactionFormScreen> {
  late TransactionType _type;
  int? _accountId;
  int? _toAccountId;
  int? _categoryId;
  late DateTime _date;
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  final _newCategoryController = TextEditingController();

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _type = existing?.type ?? TransactionType.expense;
    _accountId = existing?.accountId;
    _toAccountId = existing?.toAccountId;
    _categoryId = existing?.categoryId;
    _date = existing?.date ?? DateTime.now();
    if (existing != null) {
      _amountController.text = formatCentsAsYuan(existing.amount);
      _noteController.text = existing.note ?? '';
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    _newCategoryController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _date = picked);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _submit() async {
    final accountId = _accountId;
    if (accountId == null) {
      _showMessage('請先新增並選擇一個帳戶');
      return;
    }
    final amountYuan = double.tryParse(_amountController.text);
    if (amountYuan == null || amountYuan <= 0) {
      _showMessage('請輸入正確的金額');
      return;
    }
    if (_type == TransactionType.transfer &&
        (_toAccountId == null || _toAccountId == accountId)) {
      _showMessage('請選擇一個不同的「到帳戶」');
      return;
    }

    final amountCents = (amountYuan * 100).round();
    final note = _noteController.text.trim().isEmpty
        ? null
        : _noteController.text.trim();
    final categoryId = _type == TransactionType.transfer ? null : _categoryId;
    final toAccountId = _type == TransactionType.transfer ? _toAccountId : null;

    final repo = ref.read(transactionRepositoryProvider);
    if (_isEditing) {
      await repo.update(
        id: widget.existing!.id,
        accountId: accountId,
        toAccountId: toAccountId,
        categoryId: categoryId,
        type: _type,
        amount: amountCents,
        date: _date,
        note: note,
      );
    } else {
      await repo.add(
        accountId: accountId,
        toAccountId: toAccountId,
        categoryId: categoryId,
        type: _type,
        amount: amountCents,
        date: _date,
        note: note,
      );
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('刪除交易'),
        content: const Text('確定要刪除這筆交易嗎？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('刪除'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(transactionRepositoryProvider).delete(widget.existing!.id);
      if (mounted) Navigator.of(context).pop();
    }
  }

  Future<void> _addDefaultAccount() async {
    final created = await ref
        .read(accountRepositoryProvider)
        .add(name: '現金', type: AccountType.cash);
    setState(() => _accountId = created.id);
  }

  Future<void> _addCategory(CategoryType type) async {
    final name = _newCategoryController.text.trim();
    if (name.isEmpty) return;
    final created = await ref
        .read(categoryRepositoryProvider)
        .add(name: name, type: type);
    _newCategoryController.clear();
    setState(() => _categoryId = created.id);
  }

  @override
  Widget build(BuildContext context) {
    final accountsAsync = ref.watch(accountListProvider);
    final categoriesAsync = ref.watch(categoryListProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? '編輯交易' : '新增交易'),
        actions: [
          if (_isEditing)
            IconButton(
              onPressed: _delete,
              icon: const Icon(Icons.delete_outline),
              tooltip: '刪除',
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<TransactionType>(
            segments: const [
              ButtonSegment(value: TransactionType.expense, label: Text('支出')),
              ButtonSegment(value: TransactionType.income, label: Text('收入')),
              ButtonSegment(value: TransactionType.transfer, label: Text('轉帳')),
            ],
            selected: {_type},
            onSelectionChanged: (selection) => setState(() {
              _type = selection.first;
              _categoryId = null;
            }),
          ),
          const SizedBox(height: 16),
          accountsAsync.when(
            data: (accounts) {
              if (accounts.isEmpty) {
                return ElevatedButton(
                  onPressed: _addDefaultAccount,
                  child: const Text('新增預設帳戶「現金」'),
                );
              }
              if (_accountId == null || !accounts.any((a) => a.id == _accountId)) {
                _accountId = accounts.first.id;
              }
              return DropdownButtonFormField<int>(
                initialValue: _accountId,
                decoration: InputDecoration(
                  labelText: _type == TransactionType.transfer ? '從帳戶' : '帳戶',
                ),
                items: [
                  for (final account in accounts)
                    DropdownMenuItem(value: account.id, child: Text(account.name)),
                ],
                onChanged: (value) => setState(() => _accountId = value),
              );
            },
            loading: () => const CircularProgressIndicator(),
            error: (error, stackTrace) => Text('帳戶讀取失敗：$error'),
          ),
          if (_type == TransactionType.transfer) ...[
            const SizedBox(height: 12),
            accountsAsync.when(
              data: (accounts) {
                final options =
                    accounts.where((a) => a.id != _accountId).toList();
                final value =
                    options.any((a) => a.id == _toAccountId) ? _toAccountId : null;
                return DropdownButtonFormField<int>(
                  initialValue: value,
                  decoration: const InputDecoration(labelText: '到帳戶'),
                  items: [
                    for (final account in options)
                      DropdownMenuItem(
                        value: account.id,
                        child: Text(account.name),
                      ),
                  ],
                  onChanged: (value) => setState(() => _toAccountId = value),
                );
              },
              loading: () => const SizedBox.shrink(),
              error: (error, stackTrace) => Text('帳戶讀取失敗：$error'),
            ),
          ],
          if (_type != TransactionType.transfer) ...[
            const SizedBox(height: 12),
            categoriesAsync.when(
              data: (categories) {
                final categoryType = _type == TransactionType.income
                    ? CategoryType.income
                    : CategoryType.expense;
                final filtered =
                    categories.where((c) => c.type == categoryType).toList();
                final value =
                    filtered.any((c) => c.id == _categoryId) ? _categoryId : null;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DropdownButtonFormField<int?>(
                      initialValue: value,
                      decoration: const InputDecoration(labelText: '分類（可不選）'),
                      items: [
                        const DropdownMenuItem(value: null, child: Text('不選分類')),
                        for (final category in filtered)
                          DropdownMenuItem(
                            value: category.id,
                            child: Text(category.name),
                          ),
                      ],
                      onChanged: (value) => setState(() => _categoryId = value),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            key: const Key('newCategoryField'),
                            controller: _newCategoryController,
                            decoration: const InputDecoration(labelText: '快速新增分類'),
                          ),
                        ),
                        IconButton(
                          onPressed: () => _addCategory(categoryType),
                          icon: const Icon(Icons.add),
                          tooltip: '新增分類',
                        ),
                      ],
                    ),
                  ],
                );
              },
              loading: () => const CircularProgressIndicator(),
              error: (error, stackTrace) => Text('分類讀取失敗：$error'),
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            key: const Key('amountField'),
            controller: _amountController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: '金額（元）'),
          ),
          const SizedBox(height: 12),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('日期'),
            subtitle: Text(_formatDate(_date)),
            trailing: const Icon(Icons.calendar_today),
            onTap: _pickDate,
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('noteField'),
            controller: _noteController,
            decoration: const InputDecoration(labelText: '備註（可不填）'),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: _submit,
            child: Text(_isEditing ? '儲存' : '新增交易'),
          ),
        ],
      ),
    );
  }
}

String _formatDate(DateTime date) {
  return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}
