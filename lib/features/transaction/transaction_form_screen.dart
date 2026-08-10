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
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDialog<DateTime>(
      context: context,
      builder: (_) => _DateFieldPickerDialog(initialDate: _date),
    );
    if (picked != null) setState(() => _date = picked);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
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

  /// 分類格子最後一格的「+」：跳出一個只問名稱的小視窗，新增後直接選取
  /// 剛新增的分類。取代原本另外一整列的「快速新增分類」輸入框。
  Future<void> _openAddCategoryDialog(CategoryType type) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _AddCategoryDialog(type: type),
    );
    if (name == null || name.isEmpty) return;
    final created = await ref
        .read(categoryRepositoryProvider)
        .add(name: name, type: type);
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
          DropdownMenuItem(
            value: account.id,
            child: Text(
              account.name,
              style: const TextStyle(fontSize: 16, color: ClaudeColors.ink),
            ),
          ),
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
        // 縮到 kMinInteractiveDimension（48）——比預設 AppBar 的 56 矮，
        // 但還是留了返回鍵/刪除鍵的 IconButton 標準點擊區塊，不會被裁切。
        toolbarHeight: kMinInteractiveDimension,
        title: Text(
          _isEditing ? '編輯交易' : '新增交易',
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        actions: [
          if (_isEditing)
            IconButton(
              onPressed: _delete,
              icon: const Icon(Icons.delete_outline),
              tooltip: '刪除',
            ),
        ],
      ),
      body: Column(
        children: [
          // 貼齊畫面兩側、放在 AppBar 正下方（不在 ListView 的內距裡面），
          // 底線才能貼齊整個寬度。
          _TransactionTypeTabs(
            selected: _type,
            onChanged: (type) => setState(() {
              _type = type;
              _categoryId = null;
            }),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _FormRow(
                  label: '日期',
                  child: InkWell(
                    onTap: _pickDate,
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _formatDateRow(_date),
                            style: const TextStyle(
                              fontSize: 16,
                              color: ClaudeColors.ink,
                            ),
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
                          child: const Text(
                            '新增預設帳戶「現金」',
                            style: TextStyle(fontSize: 16),
                          ),
                        ),
                      );
                    }
                    if (_accountId == null ||
                        !accounts.any((a) => a.id == _accountId)) {
                      _accountId = accounts.first.id;
                    }
                    final fromRow = _FormRow(
                      label: _type == TransactionType.transfer ? '由' : '帳戶',
                      child: _accountDropdown(
                        value: _accountId,
                        items: accounts,
                        onChanged: (value) =>
                            setState(() => _accountId = value),
                      ),
                    );
                    if (_type != TransactionType.transfer) return fromRow;

                    final options = accounts
                        .where((a) => a.id != _accountId)
                        .toList();
                    final toValue = options.any((a) => a.id == _toAccountId)
                        ? _toAccountId
                        : null;
                    return Column(
                      children: [
                        fromRow,
                        _FormRow(
                          label: '至',
                          child: _accountDropdown(
                            value: toValue,
                            items: options,
                            onChanged: (value) =>
                                setState(() => _toAccountId = value),
                          ),
                        ),
                      ],
                    );
                  },
                  loading: () => const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (error, stackTrace) => Text(
                    '帳戶讀取失敗：$error',
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
                if (_type != TransactionType.transfer)
                  categoriesAsync.when(
                    data: (categories) {
                      final categoryType = _type == TransactionType.income
                          ? CategoryType.income
                          : CategoryType.expense;
                      final filtered = categories
                          .where((c) => c.type == categoryType)
                          .toList();
                      final value = filtered.any((c) => c.id == _categoryId)
                          ? _categoryId
                          : null;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 12, bottom: 8),
                            child: Text(
                              _type == TransactionType.income ? '收入分類' : '支出分類',
                              style: const TextStyle(
                                fontSize: 16,
                                color: ClaudeColors.mutedIcon,
                              ),
                            ),
                          ),
                          GridView.count(
                            crossAxisCount: 5,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 4,
                            childAspectRatio: 0.8,
                            children: [
                              for (final category in filtered)
                                _CategoryIconItem(
                                  label: category.name,
                                  icon: _resolveCategoryIcon(category.icon, category.name),
                                  color: _categoryColor(category.id),
                                  selected: value == category.id,
                                  onTap: () =>
                                      setState(() => _categoryId = category.id),
                                ),
                              _CategoryIconItem(
                                label: '其他',
                                icon: Icons.more_horiz,
                                color: ClaudeColors.mutedIcon,
                                selected: value == null,
                                onTap: () => setState(() => _categoryId = null),
                              ),
                              _AddCategoryTile(
                                onTap: () => _openAddCategoryDialog(categoryType),
                              ),
                            ],
                          ),
                        ],
                      );
                    },
                    loading: () => const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    error: (error, stackTrace) => Text(
                      '分類讀取失敗：$error',
                      style: const TextStyle(fontSize: 16),
                    ),
                  ),
                _FormRow(
                  label: '金額',
                  child: TextField(
                    key: const Key('amountField'),
                    controller: _amountController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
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
                    style: const TextStyle(fontSize: 16, color: ClaudeColors.ink),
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
                  child: Text(
                    _isEditing ? '儲存' : '新增交易',
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 交易類型（支出/收入/轉帳）選擇列：貼齊畫面兩側放在 AppBar 正下方，
/// 三個分頁等寬排列，選中的那個文字加粗、底下一條強調色底線，其餘維持
/// 灰階文字、沒有底線，取代原本方框樣式的 SegmentedButton。
class _TransactionTypeTabs extends StatelessWidget {
  const _TransactionTypeTabs({required this.selected, required this.onChanged});

  final TransactionType selected;
  final ValueChanged<TransactionType> onChanged;

  static const _tabs = [
    (TransactionType.expense, '支出'),
    (TransactionType.income, '收入'),
    (TransactionType.transfer, '轉帳'),
  ];

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: ClaudeColors.cream,
        border: Border(
          bottom: BorderSide(
            color: ClaudeColors.mutedIcon.withValues(alpha: 0.15),
          ),
        ),
      ),
      child: Row(
        children: [
          for (final (type, label) in _tabs)
            Expanded(
              child: _TransactionTypeTab(
                label: label,
                isSelected: type == selected,
                onTap: () => onChanged(type),
              ),
            ),
        ],
      ),
    );
  }
}

class _TransactionTypeTab extends StatelessWidget {
  const _TransactionTypeTab({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        // 底部不留內距，讓橘色底線直接貼齊分頁列容器的下邊緣，跟外層
        // 那條貫穿整列的黑色分隔線同一個高度，而不是中間空一截。
        padding: const EdgeInsets.only(top: 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 16,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                color: isSelected ? ClaudeColors.ink : ClaudeColors.mutedIcon,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              height: 3,
              width: 28,
              decoration: BoxDecoration(
                color: isSelected ? ClaudeColors.accent : Colors.transparent,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 分類格子「+」跳出的新增分類小視窗：自己是一個 StatefulWidget，在自己
/// 的 dispose() 才釋放 [TextEditingController]。原本在呼叫端（`_openAdd
/// CategoryDialog`）用區域變數管理 controller、showDialog 一 return 就手動
/// dispose，會在對話框的關閉動畫還沒真正跑完、TextField 還掛在畫面上時
/// 就把 controller 拆了，炸「A TextEditingController was used after being
/// disposed」；交給 Flutter 框架照著 widget 生命週期走就不會有這個問題。
class _AddCategoryDialog extends StatefulWidget {
  const _AddCategoryDialog({required this.type});

  final CategoryType type;

  @override
  State<_AddCategoryDialog> createState() => _AddCategoryDialogState();
}

class _AddCategoryDialogState extends State<_AddCategoryDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.type == CategoryType.income ? '新增收入分類' : '新增支出分類',
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
      ),
      content: TextField(
        key: const Key('newCategoryField'),
        controller: _controller,
        autofocus: true,
        style: const TextStyle(fontSize: 16, color: ClaudeColors.ink),
        decoration: const InputDecoration(hintText: '分類名稱'),
        onSubmitted: (value) => Navigator.of(context).pop(value.trim()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消', style: TextStyle(fontSize: 16)),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: const Text('新增', style: TextStyle(fontSize: 16)),
        ),
      ],
    );
  }
}

const _weekdayLabels = ['一', '二', '三', '四', '五', '六', '日'];

String _formatDateRow(DateTime date) {
  final weekday = _weekdayLabels[date.weekday - 1];
  return '${date.year}/${date.month}/${date.day}（週$weekday）';
}

/// 「日期」欄位跳出的選取日期小視窗：不放任何標題文字，只留月曆本體
/// （月份導覽列＋星期標題＋日期格）。月曆改用自訂的 [_DateFieldCalendar]，
/// 不用 Flutter 內建的 `CalendarDatePicker`，因為原生元件選完年份後只能
/// 回到日期格，靠 `<`/`>` 一個月一個月換過去；自訂版選完年份會先接著
/// 跳出月份選擇畫面，選好月份才切回日期格。
class _DateFieldPickerDialog extends StatefulWidget {
  const _DateFieldPickerDialog({required this.initialDate});

  final DateTime initialDate;

  @override
  State<_DateFieldPickerDialog> createState() => _DateFieldPickerDialogState();
}

class _DateFieldPickerDialogState extends State<_DateFieldPickerDialog> {
  late DateTime _selected = widget.initialDate;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      content: SizedBox(
        width: 320,
        child: _DateFieldCalendar(
          initialDate: _selected,
          onDateChanged: (date) => setState(() => _selected = date),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消', style: TextStyle(fontSize: 16)),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_selected),
          child: const Text('確定', style: TextStyle(fontSize: 16)),
        ),
      ],
    );
  }
}

enum _DateFieldPickerMode { day, year, month }

/// 月曆本體：day/year/month 三種模式切換。day 模式的導覽列中間文字
/// （「{年}年{月}月 ▾」）可以點選，會先跳到 year 模式選年份，選好年份
/// 自動進入 month 模式選月份，選好月份再自動切回 day 模式、已經停在
/// 剛選的那個年月；day 模式本身仍保留 `<`/`>` 可以一個月一個月換。
class _DateFieldCalendar extends StatefulWidget {
  const _DateFieldCalendar({required this.initialDate, required this.onDateChanged});

  final DateTime initialDate;
  final ValueChanged<DateTime> onDateChanged;

  @override
  State<_DateFieldCalendar> createState() => _DateFieldCalendarState();
}

class _DateFieldCalendarState extends State<_DateFieldCalendar> {
  static const _minYear = 2000;
  static const _maxYear = 2100;
  static const _yearWindowSize = 12;

  late DateTime _viewMonth = DateTime(widget.initialDate.year, widget.initialDate.month);
  late DateTime _selected = widget.initialDate;
  late int _yearWindowStart = _centeredYearWindowStart(_selected.year);
  _DateFieldPickerMode _mode = _DateFieldPickerMode.day;

  int _centeredYearWindowStart(int year) =>
      (year - 5).clamp(_minYear, _maxYear - _yearWindowSize + 1);

  void _changeViewMonth(int delta) {
    setState(() => _viewMonth = DateTime(_viewMonth.year, _viewMonth.month + delta));
  }

  void _openYearPicker() {
    setState(() {
      _yearWindowStart = _centeredYearWindowStart(_viewMonth.year);
      _mode = _DateFieldPickerMode.year;
    });
  }

  void _shiftYearWindow(int delta) {
    setState(
      () => _yearWindowStart = (_yearWindowStart + delta).clamp(
        _minYear,
        _maxYear - _yearWindowSize + 1,
      ),
    );
  }

  void _onYearPicked(int year) {
    setState(() {
      _viewMonth = DateTime(year, _viewMonth.month);
      _mode = _DateFieldPickerMode.month;
    });
  }

  void _onMonthPicked(int month) {
    setState(() {
      _viewMonth = DateTime(_viewMonth.year, month);
      _mode = _DateFieldPickerMode.day;
    });
  }

  void _onDayPicked(DateTime day) {
    setState(() => _selected = day);
    widget.onDateChanged(day);
  }

  @override
  Widget build(BuildContext context) {
    switch (_mode) {
      case _DateFieldPickerMode.year:
        return _DateFieldYearGrid(
          windowStart: _yearWindowStart,
          selectedYear: _selected.year,
          onWindowShift: _shiftYearWindow,
          onYearPicked: _onYearPicked,
        );
      case _DateFieldPickerMode.month:
        return _DateFieldMonthGrid(
          year: _viewMonth.year,
          selectedMonth: _selected.month,
          onMonthPicked: _onMonthPicked,
        );
      case _DateFieldPickerMode.day:
        return _DateFieldDayGrid(
          month: _viewMonth,
          selected: _selected,
          onChangeMonth: _changeViewMonth,
          onHeaderTap: _openYearPicker,
          onDaySelected: _onDayPicked,
        );
    }
  }
}

/// [_DateFieldCalendar] 的年份選擇畫面：一次顯示 12 年，`<`/`>` 一次翻
/// 整個 12 年區間（限制在 2000~2100），點哪一年就直接選那年。
class _DateFieldYearGrid extends StatelessWidget {
  const _DateFieldYearGrid({
    required this.windowStart,
    required this.selectedYear,
    required this.onWindowShift,
    required this.onYearPicked,
  });

  final int windowStart;
  final int selectedYear;
  final ValueChanged<int> onWindowShift;
  final ValueChanged<int> onYearPicked;

  static const _minYear = 2000;
  static const _maxYear = 2100;
  static const _windowSize = 12;

  @override
  Widget build(BuildContext context) {
    final windowEnd = windowStart + _windowSize - 1;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left),
              tooltip: '上 12 年',
              onPressed: windowStart > _minYear ? () => onWindowShift(-_windowSize) : null,
            ),
            Text(
              '$windowStart – $windowEnd',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: ClaudeColors.ink,
              ),
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right),
              tooltip: '下 12 年',
              onPressed: windowEnd < _maxYear ? () => onWindowShift(_windowSize) : null,
            ),
          ],
        ),
        GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1.5,
          children: [
            for (var year = windowStart; year <= windowEnd; year++)
              _DateFieldOptionTile(
                label: '$year',
                isSelected: year == selectedYear,
                onTap: () => onYearPicked(year),
              ),
          ],
        ),
      ],
    );
  }
}

/// [_DateFieldCalendar] 的月份選擇畫面：純粹 12 個月份格子（年份已經在
/// 上一步的 [_DateFieldYearGrid] 選好了）。
class _DateFieldMonthGrid extends StatelessWidget {
  const _DateFieldMonthGrid({
    required this.year,
    required this.selectedMonth,
    required this.onMonthPicked,
  });

  final int year;
  final int selectedMonth;
  final ValueChanged<int> onMonthPicked;

  static const _monthLabels = [
    '1月', '2月', '3月', '4月', '5月', '6月',
    '7月', '8月', '9月', '10月', '11月', '12月',
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            '$year年',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: ClaudeColors.ink,
            ),
          ),
        ),
        GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1.5,
          children: [
            for (var month = 1; month <= 12; month++)
              _DateFieldOptionTile(
                label: _monthLabels[month - 1],
                isSelected: month == selectedMonth,
                onTap: () => onMonthPicked(month),
              ),
          ],
        ),
      ],
    );
  }
}

/// [_DateFieldYearGrid] 跟 [_DateFieldMonthGrid] 共用的單一選項格子。
class _DateFieldOptionTile extends StatelessWidget {
  const _DateFieldOptionTile({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected ? ClaudeColors.accent : ClaudeColors.cream,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 16,
              color: isSelected ? Colors.white : ClaudeColors.ink,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

/// [_DateFieldCalendar] 的日期格畫面：導覽列（`<`/`>` 換月，中間「{年}年
/// {月}月 ▾」可點選跳到年份選擇）＋星期標題＋完整一個月的日期格（頭尾
/// 補齊上/下月，灰階顯示但仍可點選）。
class _DateFieldDayGrid extends StatelessWidget {
  const _DateFieldDayGrid({
    required this.month,
    required this.selected,
    required this.onChangeMonth,
    required this.onHeaderTap,
    required this.onDaySelected,
  });

  final DateTime month;
  final DateTime selected;
  final ValueChanged<int> onChangeMonth;
  final VoidCallback onHeaderTap;
  final ValueChanged<DateTime> onDaySelected;

  static const _gridWeekdayLabels = ['日', '一', '二', '三', '四', '五', '六'];

  @override
  Widget build(BuildContext context) {
    final dates = _dateFieldMonthGridDates(month);
    final today = DateTime.now();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left),
              tooltip: '上個月',
              onPressed: () => onChangeMonth(-1),
            ),
            InkWell(
              onTap: onHeaderTap,
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${month.year}年${month.month}月',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: ClaudeColors.ink,
                      ),
                    ),
                    const Icon(Icons.arrow_drop_down, color: ClaudeColors.ink),
                  ],
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right),
              tooltip: '下個月',
              onPressed: () => onChangeMonth(1),
            ),
          ],
        ),
        Row(
          children: [
            for (final label in _gridWeekdayLabels)
              Expanded(
                child: Center(
                  child: Text(
                    label,
                    style: const TextStyle(fontSize: 16, color: ClaudeColors.mutedIcon),
                  ),
                ),
              ),
          ],
        ),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 1,
          children: [
            for (final date in dates)
              _DateFieldDayCell(
                day: date.day,
                isCurrentMonth: date.year == month.year && date.month == month.month,
                isSelected: _isSameDate(date, selected),
                isToday: _isSameDate(date, today),
                onTap: () => onDaySelected(date),
              ),
          ],
        ),
      ],
    );
  }
}

/// [_DateFieldDayGrid] 裡的單一日期格：今天用實心圓、選取中用外框圓，
/// 跟主月曆（calendar_view）用同一套視覺語言。
class _DateFieldDayCell extends StatelessWidget {
  const _DateFieldDayCell({
    required this.day,
    required this.isCurrentMonth,
    required this.isSelected,
    required this.isToday,
    required this.onTap,
  });

  final int day;
  final bool isCurrentMonth;
  final bool isSelected;
  final bool isToday;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textColor = !isCurrentMonth
        ? ClaudeColors.mutedIcon.withValues(alpha: 0.35)
        : isSelected
        ? Colors.white
        : ClaudeColors.ink;

    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Center(
        child: Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isSelected ? ClaudeColors.accent : null,
            border: (isToday && !isSelected)
                ? Border.all(color: ClaudeColors.accent, width: 1.5)
                : null,
          ),
          child: Text(
            '$day',
            style: TextStyle(fontSize: 16, color: textColor, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }
}

/// 把 `month` 那一整個月補齊成完整週次（週日開頭）的日期清單，長度一定
/// 是 7 的倍數（4~6 週）。
List<DateTime> _dateFieldMonthGridDates(DateTime month) {
  final firstOfMonth = DateTime(month.year, month.month);
  final startOfGrid = firstOfMonth.subtract(Duration(days: firstOfMonth.weekday % 7));
  final lastOfMonth = DateTime(month.year, month.month + 1, 0);
  final daysAfter = 6 - (lastOfMonth.weekday % 7);
  final totalDays = lastOfMonth.difference(startOfGrid).inDays + 1 + daysAfter;
  return List.generate(totalDays, (i) => startOfGrid.add(Duration(days: i)));
}

bool _isSameDate(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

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
          bottom: BorderSide(
            color: ClaudeColors.mutedIcon.withValues(alpha: 0.15),
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 64,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 16,
                color: ClaudeColors.mutedIcon,
              ),
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}

/// 分類建立時可以存一個 icon 識別字串（見 [_defaultCategoryIcons]），這裡
/// 優先用那個字串對應圖示；沒有存（例如使用者自行在「分類與標籤」畫面
/// 新增的分類）就退回用名稱關鍵字猜一個大致相符的圖示。
IconData _resolveCategoryIcon(String? iconKey, String name) {
  final mapped = iconKey == null ? null : _defaultCategoryIcons[iconKey];
  return mapped ?? _categoryIcon(name);
}

/// 預設分類（見 database.dart 的 `_seedDefaultCategories`）存的 icon
/// 識別字串 → 實際圖示對照表。
const _defaultCategoryIcons = <String, IconData>{
  'restaurant': Icons.restaurant,
  'home': Icons.home,
  'local_hospital': Icons.local_hospital,
  'directions_car': Icons.directions_car,
  'shopping_bag': Icons.shopping_bag,
  'business_center': Icons.business_center,
  'school': Icons.school,
};

/// 分類名稱關鍵字對應圖示，給沒有存 icon 識別字串的分類（使用者自訂的）
/// 用，對應不到的分類就用預設的標籤圖示。
IconData _categoryIcon(String name) {
  const keywordIcons = <String, IconData>{
    '飲食': Icons.restaurant,
    '餐飲': Icons.restaurant,
    '食物': Icons.restaurant,
    '早餐': Icons.restaurant,
    '家庭': Icons.home,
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
    '家教': Icons.school,
    '學': Icons.school,
    '旅遊': Icons.flight,
    '保險': Icons.shield,
    '投資': Icons.trending_up,
    '薪資': Icons.payments,
    '獎金': Icons.card_giftcard,
    '公司': Icons.business_center,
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
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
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
              fontSize: 16,
              fontWeight: selected ? FontWeight.bold : FontWeight.normal,
              color: selected ? ClaudeColors.ink : ClaudeColors.mutedIcon,
            ),
          ),
        ],
      ),
    );
  }
}

/// 分類格子最後一格：跟 [_CategoryIconItem] 同樣的尺寸排版，但用虛線圈＋
/// 「+」取代實心色塊，點下去跳出新增分類的小視窗，取代原本另外一整列的
/// 「快速新增分類」輸入框。
class _AddCategoryTile extends StatelessWidget {
  const _AddCategoryTile({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: ClaudeColors.mutedIcon, width: 1.5),
            ),
            child: const Icon(
              Icons.add,
              color: ClaudeColors.mutedIcon,
              size: 24,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            '新增',
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 16, color: ClaudeColors.mutedIcon),
          ),
        ],
      ),
    );
  }
}
