import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/money_format.dart';
import '../../core/theme.dart';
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

  /// 借用「金額」等欄位共用的無邊框樣式，讓它們融入列表列的排版，而不是
  /// 各自一個獨立的方框輸入框。
  Widget _accountDropdown({
    required int? value,
    required List<Account> items,
    required ValueChanged<int?> onChanged,
  }) {
    return DropdownButtonFormField<int>(
      initialValue: value,
      isExpanded: true,
      decoration: const InputDecoration(
        border: InputBorder.none,
        isDense: true,
        contentPadding: EdgeInsets.zero,
      ),
      items: [
        for (final account in items)
          DropdownMenuItem(value: account.id, child: Text(account.name)),
      ],
      onChanged: onChanged,
    );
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
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<TransactionType>(
              showSelectedIcon: false,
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
          ),
          const SizedBox(height: 8),
          _FormRow(
            label: '日期',
            child: InkWell(
              onTap: _pickDate,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _formatDateRow(_date),
                      style: const TextStyle(fontSize: 15, color: ClaudeColors.ink),
                    ),
                  ),
                  const Icon(
                    Icons.calendar_today,
                    size: 18,
                    color: ClaudeColors.mutedIcon,
                  ),
                ],
              ),
            ),
          ),
          accountsAsync.when(
            data: (accounts) {
              if (accounts.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: ElevatedButton(
                    onPressed: _addDefaultAccount,
                    child: const Text('新增預設帳戶「現金」'),
                  ),
                );
              }
              if (_accountId == null || !accounts.any((a) => a.id == _accountId)) {
                _accountId = accounts.first.id;
              }
              final fromRow = _FormRow(
                label: _type == TransactionType.transfer ? '由' : '帳戶',
                child: _accountDropdown(
                  value: _accountId,
                  items: accounts,
                  onChanged: (value) => setState(() => _accountId = value),
                ),
              );
              if (_type != TransactionType.transfer) return fromRow;

              final options = accounts.where((a) => a.id != _accountId).toList();
              final toValue =
                  options.any((a) => a.id == _toAccountId) ? _toAccountId : null;
              return Column(
                children: [
                  fromRow,
                  _FormRow(
                    label: '至',
                    child: _accountDropdown(
                      value: toValue,
                      items: options,
                      onChanged: (value) => setState(() => _toAccountId = value),
                    ),
                  ),
                ],
              );
            },
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, stackTrace) => Text('帳戶讀取失敗：$error'),
          ),
          if (_type != TransactionType.transfer)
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
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 12, bottom: 8),
                      child: Text(
                        '分類',
                        style: TextStyle(fontSize: 14, color: ClaudeColors.mutedIcon),
                      ),
                    ),
                    Wrap(
                      spacing: 16,
                      runSpacing: 12,
                      children: [
                        _CategoryIconItem(
                          label: '不選',
                          icon: Icons.block,
                          color: ClaudeColors.mutedIcon,
                          selected: value == null,
                          onTap: () => setState(() => _categoryId = null),
                        ),
                        for (final category in filtered)
                          _CategoryIconItem(
                            label: category.name,
                            icon: _categoryIcon(category.name),
                            color: _categoryColor(category.id),
                            selected: value == category.id,
                            onTap: () => setState(() => _categoryId = category.id),
                          ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Row(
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
                    ),
                  ],
                );
              },
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (error, stackTrace) => Text('分類讀取失敗：$error'),
            ),
          _FormRow(
            label: '金額',
            child: TextField(
              key: const Key('amountField'),
              controller: _amountController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: ClaudeColors.ink,
              ),
              decoration: const InputDecoration(
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
                hintText: '0',
              ),
            ),
          ),
          _FormRow(
            label: '備註',
            child: TextField(
              key: const Key('noteField'),
              controller: _noteController,
              decoration: const InputDecoration(
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
                hintText: '可不填',
              ),
            ),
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

const _weekdayLabels = ['一', '二', '三', '四', '五', '六', '日'];

String _formatDateRow(DateTime date) {
  final weekday = _weekdayLabels[date.weekday - 1];
  return '${date.year}/${date.month}/${date.day}（週$weekday）';
}

/// 表單列的共用排版：左邊固定寬度的欄位名稱，右邊是欄位內容，底部一條細線
/// 取代原本每個欄位各自的方框，模仿參考圖片中一列一列的簡潔清單樣式。
class _FormRow extends StatelessWidget {
  const _FormRow({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: ClaudeColors.mutedIcon.withValues(alpha: 0.15)),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 64,
            child: Text(
              label,
              style: const TextStyle(fontSize: 14, color: ClaudeColors.mutedIcon),
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}

/// 分類目前只有名稱，沒有專屬圖示欄位，這裡用關鍵字對應一個大致相符的
/// 圖示（對應不到的分類就用預設的標籤圖示），不是使用者可自訂圖示。
IconData _categoryIcon(String name) {
  const keywordIcons = <String, IconData>{
    '飲食': Icons.restaurant,
    '餐飲': Icons.restaurant,
    '食物': Icons.restaurant,
    '早餐': Icons.restaurant,
    '交通': Icons.directions_car,
    '油': Icons.local_gas_station,
    '停車': Icons.local_parking,
    '購物': Icons.shopping_bag,
    '衣': Icons.checkroom,
    '娛樂': Icons.sports_esports,
    '電影': Icons.movie,
    '醫療': Icons.local_hospital,
    '藥': Icons.medication,
    '生活': Icons.home,
    '居家': Icons.home,
    '房': Icons.home,
    '水電': Icons.bolt,
    '通訊': Icons.phone_iphone,
    '網路': Icons.wifi,
    '教育': Icons.school,
    '學': Icons.school,
    '旅遊': Icons.flight,
    '保險': Icons.shield,
    '投資': Icons.trending_up,
    '薪資': Icons.payments,
    '獎金': Icons.card_giftcard,
    '兼職': Icons.work_outline,
    '工作': Icons.work_outline,
    '寵物': Icons.pets,
    '運動': Icons.fitness_center,
    '禮物': Icons.redeem,
    '捐': Icons.volunteer_activism,
  };
  for (final entry in keywordIcons.entries) {
    if (name.contains(entry.key)) return entry.value;
  }
  return Icons.label_outline;
}

/// 分類也沒有專屬顏色欄位，用分類 id 固定對應一個色票，讓同一個分類每次
/// 顯示的顏色都一樣，而且視覺上跟參考圖片一樣每個分類顏色都不同。
const _categoryColorPalette = <Color>[
  ClaudeColors.accent,
  ClaudeColors.income,
  Color(0xFF6E8AA6),
  ClaudeColors.expense,
  Color(0xFFA687B0),
  Color(0xFFC9A24B),
  Color(0xFF5FA8A0),
  Color(0xFF9C8AD9),
];

Color _categoryColor(int id) =>
    _categoryColorPalette[id % _categoryColorPalette.length];

/// 分類格子：彩色圓形圖示 + 底下標籤文字，模仿參考圖片的分類選取排版；
/// 選取中的分類圓圈會多一圈深色外框。
class _CategoryIconItem extends StatelessWidget {
  const _CategoryIconItem({
    required this.label,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 64,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color,
                border: selected
                    ? Border.all(color: ClaudeColors.ink, width: 2)
                    : null,
              ),
              child: Icon(icon, color: Colors.white, size: 24),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                color: selected ? ClaudeColors.ink : ClaudeColors.mutedIcon,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
