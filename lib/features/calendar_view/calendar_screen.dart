import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/money_format.dart';
import '../../core/theme.dart';
import '../../data/local/database.dart';
import '../../data/local/tables.dart';
import '../../data/providers.dart';
import '../category/category_tag_management_screen.dart';
import '../transaction/transaction_form_screen.dart';

/// 月曆分頁（由 [HomeShell] 當作其中一個分頁掛載）：上方是月曆（每天
/// 顯示收支合計），表頭左右箭頭跟目前顯示單位一致——展開狀態（月曆
/// 檢視）跳整個月、收起狀態（單週檢視）跳一週；下方是點選日期後的
/// 當天交易明細。展開狀態
/// 顯示完整一個月（含補齊頭尾的上/下月日期，共 4~6 橫列），畫面最多只
/// 露出 4 橫列高度，超過的部分用上下滑動瀏覽；第一次進入或換月份時，
/// 會自動捲動到能看到「今天」（或目前選取日期）的位置。收起後只顯示
/// 第一橫列那一週，其餘空間都讓給明細。底部導覽列跟「新增交易」按鍵
/// 由 [HomeShell] 統一提供。
class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  late DateTime _focusedMonth;
  DateTime? _selectedDay;
  bool _isExpanded = true;
  // 只在「跳到今天／換月份」這類明確的導覽動作時遞增，藉此請求
  // 月曆格捲動到能看到目標日期；單純點月曆格選日期不會動到這個值，
  // 這樣使用者手動滑動月曆後點格子選日期，畫面不會被強制捲回去。
  int _scrollRequest = 0;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _focusedMonth = DateTime(now.year, now.month);
    _selectedDay = DateTime(now.year, now.month, now.day);
  }

  /// 點月曆格/週橫列上的日期時呼叫：再次點選「已經被圈起來（選取中）」的
  /// 那一天，視為取消選取，直接跳回今天；點其他天則正常換成那一天。
  void _onDaySelected(DateTime day) {
    final selected = _selectedDay;
    final isReselectingSameDay =
        selected != null &&
        selected.year == day.year &&
        selected.month == day.month &&
        selected.day == day.day;
    final now = DateTime.now();
    final isDayToday =
        day.year == now.year && day.month == now.month && day.day == now.day;

    setState(() {
      if (isReselectingSameDay && !isDayToday) {
        _selectedDay = DateTime(now.year, now.month, now.day);
        _focusedMonth = DateTime(now.year, now.month);
        _scrollRequest++;
      } else {
        _selectedDay = day;
      }
    });
  }

  /// 收起狀態下，週的定位點：有選日期就跟著選取的日期走，否則跟著今天。
  DateTime get _weekAnchor {
    final selected = _selectedDay;
    final base = selected ?? DateTime.now();
    return DateTime(base.year, base.month, base.day);
  }

  /// 收起狀態下固定顯示在第一橫列的那一週（週日到週六）。
  List<DateTime> _currentWeekDates() {
    final anchor = _weekAnchor;
    final startOfWeek = anchor.subtract(Duration(days: anchor.weekday % 7));
    return List.generate(7, (i) => startOfWeek.add(Duration(days: i)));
  }

  /// 表頭左右箭頭：跟目前顯示的內容單位一致——展開狀態（月曆檢視）跳
  /// 整個月，收起狀態（單週檢視）跳一週。
  void _changeHeaderPeriod(int delta) {
    if (_isExpanded) {
      _changeMonth(delta);
    } else {
      _changeWeek(delta);
    }
  }

  void _changeWeek(int delta) {
    setState(() {
      final newDay = _weekAnchor.add(Duration(days: 7 * delta));
      _selectedDay = newDay;
      _focusedMonth = DateTime(newDay.year, newDay.month);
      _scrollRequest++;
    });
  }

  /// 跳整個月，保留原本選取的「幾號」，新月份天數不夠就退到當月最後
  /// 一天（例如 1/31 按下一月會落在 2/28 或 2/29）。
  void _changeMonth(int delta) {
    setState(() {
      final base = _selectedDay ?? DateTime.now();
      final newMonth = DateTime(base.year, base.month + delta);
      final lastDay = DateTime(newMonth.year, newMonth.month + 1, 0).day;
      final day = base.day > lastDay ? lastDay : base.day;
      final newDay = DateTime(newMonth.year, newMonth.month, day);
      _selectedDay = newDay;
      _focusedMonth = DateTime(newDay.year, newDay.month);
      _scrollRequest++;
    });
  }

  void _toggleExpanded() => setState(() => _isExpanded = !_isExpanded);

  /// 點表頭日期時跳出自訂的「選取日期」小視窗：標題本身就是目前選取的
  /// 年月日，點標題可以切換成年月選擇畫面快速跳到很久以前/以後的年月
  /// （見 [_DatePickerDialog]），選好後月曆會直接跳到那一天。
  Future<void> _openDatePicker() async {
    final picked = await showDialog<DateTime>(
      context: context,
      builder: (_) => _DatePickerDialog(initialDate: _selectedDay ?? DateTime.now()),
    );
    if (picked != null) {
      setState(() {
        _focusedMonth = DateTime(picked.year, picked.month);
        _selectedDay = DateTime(picked.year, picked.month, picked.day);
        _scrollRequest++;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final transactions = ref.watch(transactionListProvider).valueOrNull ?? const [];
    final accounts = ref.watch(accountListProvider).valueOrNull ?? const [];
    final categories = ref.watch(categoryListProvider).valueOrNull ?? const [];

    final dailyTotals = _computeDailyTotals(transactions);
    late final int periodIncomeCents;
    late final int periodExpenseCents;
    if (_isExpanded) {
      periodIncomeCents = dailyTotals.entries
          .where(
            (e) =>
                e.key.year == _focusedMonth.year &&
                e.key.month == _focusedMonth.month,
          )
          .fold(0, (sum, e) => sum + e.value.incomeCents);
      periodExpenseCents = dailyTotals.entries
          .where(
            (e) =>
                e.key.year == _focusedMonth.year &&
                e.key.month == _focusedMonth.month,
          )
          .fold(0, (sum, e) => sum + e.value.expenseCents);
    } else {
      final weekDates = _currentWeekDates();
      periodIncomeCents = weekDates.fold(
        0,
        (sum, d) => sum + (dailyTotals[d]?.incomeCents ?? 0),
      );
      periodExpenseCents = weekDates.fold(
        0,
        (sum, d) => sum + (dailyTotals[d]?.expenseCents ?? 0),
      );
    }
    final periodLabel = _isExpanded
        ? '${_focusedMonth.year}/${_focusedMonth.month}'
        : _weekRangeLabel(_currentWeekDates());
    // 表頭的「年月日」預設跟著今天走；使用者點了月曆上的其他日期後，
    // 就改成跟著那個被選取的日期走。月/年切換或用年月選擇器換月份時
    // 會把 _selectedDay 清空，這時退回顯示該月 1 號。
    final headerDate = _selectedDay ?? DateTime(_focusedMonth.year, _focusedMonth.month, 1);
    final selectedDay = _selectedDay;
    final selectedDayTransactions = selectedDay == null
        ? const <TransactionEntry>[]
        : transactions
              .where(
                (t) =>
                    t.date.year == selectedDay.year &&
                    t.date.month == selectedDay.month &&
                    t.date.day == selectedDay.day,
              )
              .toList();

    return Scaffold(
      appBar: AppBar(
        // 把「< 日期 >」整組放進 title，讓它們一起在 AppBar 置中，
        // 而不是 chevron_left 卡在最左邊緣、跟置中的日期不對稱。
        title: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left),
              tooltip: _isExpanded ? '上個月' : '上一週',
              onPressed: () => _changeHeaderPeriod(-1),
            ),
            InkWell(
              onTap: _openDatePicker,
              child: Text(
                '${headerDate.year}/${headerDate.month}/${headerDate.day}',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: ClaudeColors.ink,
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right),
              tooltip: _isExpanded ? '下個月' : '下一週',
              onPressed: () => _changeHeaderPeriod(1),
            ),
          ],
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(_isExpanded ? Icons.expand_less : Icons.expand_more),
            tooltip: _isExpanded ? '顯示當週' : '顯示月曆',
            onPressed: _toggleExpanded,
          ),
          IconButton(
            icon: const Icon(Icons.sell_outlined),
            tooltip: '分類與標籤',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const CategoryTagManagementScreen()),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 4),
            child: _WeekdayHeader(),
          ),
          if (_isExpanded)
            _MonthGrid(
              month: _focusedMonth,
              selectedDay: _selectedDay,
              scrollRequest: _scrollRequest,
              dailyTotals: dailyTotals,
              onDaySelected: _onDaySelected,
            )
          else
            _WeekRow(
              dates: _currentWeekDates(),
              selectedDay: _selectedDay,
              dailyTotals: dailyTotals,
              onDaySelected: _onDaySelected,
            ),
          const Divider(height: 1),
          Expanded(
            // 月曆格/週橫列現在都只佔自己實際需要的高度（4 週或 1 週），
            // 這裡是唯一的彈性子元件，會拿走剩下的全部空間給交易明細用。
            child: Column(
              children: [
                _StatsCard(
                  label: periodLabel,
                  incomeCents: periodIncomeCents,
                  expenseCents: periodExpenseCents,
                ),
                Expanded(
                  child: _DayDetailPanel(
                    selectedDay: _selectedDay,
                    transactions: selectedDayTransactions,
                    accounts: accounts,
                    categories: categories,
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

/// [_DatePickerDialog] 目前顯示的畫面。
enum _PickerMode { day, year, month }

// 跟 [_CalendarScreenState] 沒有關係，只是這個小視窗（跟「新增交易」的
// 日期欄位小視窗共用同一套設計）裡所有文字統一用的字級。
const _datePickerFontSize = 16.0;

/// [_CalendarScreenState._openDatePicker] 跳出的「選取日期」小視窗：不放
/// 任何標題文字，直接是月曆本體──跟「新增交易」表單「日期」欄位跳出的
/// 小視窗（見 transaction_form_screen.dart 的 `_DateFieldPickerDialog`）
/// 同一套設計：day/year/month 三種畫面切換，day 畫面的導覽列中間文字
/// （「{年}年{月}月 ▾」）可以點選，先跳到 year 畫面選年份，選好年份
/// 自動進入 month 畫面選月份，選好月份再自動切回 day 畫面；day 畫面本身
/// 仍保留 `<`/`>` 可以一個月一個月換。
class _DatePickerDialog extends StatefulWidget {
  const _DatePickerDialog({required this.initialDate});

  final DateTime initialDate;

  @override
  State<_DatePickerDialog> createState() => _DatePickerDialogState();
}

class _DatePickerDialogState extends State<_DatePickerDialog> {
  static const _minYear = 2000;
  static const _maxYear = 2100;
  static const _yearWindowSize = 12;

  late DateTime _viewMonth = DateTime(widget.initialDate.year, widget.initialDate.month);
  late DateTime _selected = DateTime(
    widget.initialDate.year,
    widget.initialDate.month,
    widget.initialDate.day,
  );
  // 年份選擇畫面目前顯示的 12 年區間起點，讓目前選取的年份大致落在區間中間。
  late int _yearWindowStart = (_selected.year - 5).clamp(
    _minYear,
    _maxYear - _yearWindowSize + 1,
  );
  _PickerMode _mode = _PickerMode.day;

  void _changeViewMonth(int delta) {
    setState(() => _viewMonth = DateTime(_viewMonth.year, _viewMonth.month + delta));
  }

  void _openYearPicker() {
    setState(() {
      _yearWindowStart = (_viewMonth.year - 5).clamp(_minYear, _maxYear - _yearWindowSize + 1);
      _mode = _PickerMode.year;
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
      _mode = _PickerMode.month;
    });
  }

  void _onMonthPicked(int month) {
    setState(() {
      _viewMonth = DateTime(_viewMonth.year, month);
      _mode = _PickerMode.day;
    });
  }

  void _onDayPicked(DateTime day) {
    setState(() => _selected = day);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      content: SizedBox(
        width: 300,
        child: switch (_mode) {
          _PickerMode.year => _YearGrid(
            windowStart: _yearWindowStart,
            selectedYear: _selected.year,
            onWindowShift: _shiftYearWindow,
            onYearPicked: _onYearPicked,
          ),
          _PickerMode.month => _MonthOnlyGrid(
            year: _viewMonth.year,
            selectedMonth: _selected.month,
            onMonthPicked: _onMonthPicked,
          ),
          _PickerMode.day => _DayGrid(
            month: _viewMonth,
            selected: _selected,
            onChangeMonth: _changeViewMonth,
            onHeaderTap: _openYearPicker,
            onDaySelected: _onDayPicked,
          ),
        },
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消', style: TextStyle(fontSize: _datePickerFontSize)),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_selected),
          child: const Text('確定', style: TextStyle(fontSize: _datePickerFontSize)),
        ),
      ],
    );
  }
}

/// [_DatePickerDialog] 的年份選擇畫面：一次顯示 12 年，`<`/`>`
/// 一次翻整個 12 年區間（限制在 2000~2100），點哪一年就直接選那年。
class _YearGrid extends StatelessWidget {
  const _YearGrid({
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
                fontSize: _datePickerFontSize,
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
              _PickerOptionTile(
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

/// [_DatePickerDialog] 的月份選擇畫面：純粹 12 個月份格子（年份已經在
/// 上一步的 [_YearGrid] 選好了，上方用一行文字提示目前是哪一年）。
class _MonthOnlyGrid extends StatelessWidget {
  const _MonthOnlyGrid({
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
              fontSize: _datePickerFontSize,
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
              _PickerOptionTile(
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

/// [_DatePickerDialog] 的日期格畫面：月份導覽列（`<`/`>` 換月）＋星期
/// 標題＋完整一個月的日期格（頭尾補齊上/下月，灰階顯示但仍可點選）。
class _DayGrid extends StatelessWidget {
  const _DayGrid({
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

  static const _weekdayLabels = ['日', '一', '二', '三', '四', '五', '六'];

  @override
  Widget build(BuildContext context) {
    final dates = _fullMonthGridDates(month);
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
                        fontSize: _datePickerFontSize,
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
            for (final label in _weekdayLabels)
              Expanded(
                child: Center(
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: _datePickerFontSize,
                      color: ClaudeColors.mutedIcon,
                    ),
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
              _PickerDayCell(
                day: date.day,
                isCurrentMonth: date.year == month.year && date.month == month.month,
                isSelected: _isSameDay(date, selected),
                isToday: _isSameDay(date, today),
                onTap: () => onDaySelected(date),
              ),
          ],
        ),
      ],
    );
  }
}

/// [_DayGrid] 裡的單一日期格：跟主月曆的 [_DayCell] 用同一套視覺語言
/// （今天用實心圓、選取中用外框圓），但不顯示金額，格子也小一號。
class _PickerDayCell extends StatelessWidget {
  const _PickerDayCell({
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
            style: TextStyle(
              fontSize: _datePickerFontSize,
              color: textColor,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

/// [_YearGrid] 跟 [_MonthOnlyGrid] 共用的單一選項格子（一個年份或月份）。
class _PickerOptionTile extends StatelessWidget {
  const _PickerOptionTile({required this.label, required this.isSelected, required this.onTap});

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
              fontSize: _datePickerFontSize,
              color: isSelected ? Colors.white : ClaudeColors.ink,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _DailyTotal {
  const _DailyTotal({this.incomeCents = 0, this.expenseCents = 0});

  final int incomeCents;
  final int expenseCents;
}

/// 統計卡片在收起（單週）狀態下用的標題，例如「8/2 - 8/8」。
String _weekRangeLabel(List<DateTime> weekDates) {
  final start = weekDates.first;
  final end = weekDates.last;
  return '${start.month}/${start.day} - ${end.month}/${end.day}';
}

/// 統計每一天的收入/支出合計（轉帳不計入），不限定單一月份，
/// 這樣收起狀態下橫跨月份邊界的那一週也能正確查到金額。
Map<DateTime, _DailyTotal> _computeDailyTotals(
  List<TransactionEntry> transactions,
) {
  final totals = <DateTime, _DailyTotal>{};
  for (final transaction in transactions) {
    if (transaction.type == TransactionType.transfer) continue;

    final day = DateTime(
      transaction.date.year,
      transaction.date.month,
      transaction.date.day,
    );
    final existing = totals[day] ?? const _DailyTotal();
    totals[day] = transaction.type == TransactionType.income
        ? _DailyTotal(
            incomeCents: existing.incomeCents + transaction.amount,
            expenseCents: existing.expenseCents,
          )
        : _DailyTotal(
            incomeCents: existing.incomeCents,
            expenseCents: existing.expenseCents + transaction.amount,
          );
  }
  return totals;
}

/// 月曆上方的統計卡片：展開狀態顯示當月（如「2026年8月」），收起狀態顯示
/// 當週日期範圍（如「8/2 - 8/8」），後面接著收入／支出／總計（收入-支出，
/// 不含轉帳），總計正數用收入的綠色、負數用支出的紅色。
class _StatsCard extends StatelessWidget {
  const _StatsCard({
    required this.label,
    required this.incomeCents,
    required this.expenseCents,
  });

  final String label;
  final int incomeCents;
  final int expenseCents;

  @override
  Widget build(BuildContext context) {
    final netCents = incomeCents - expenseCents;
    final netColor = netCents >= 0 ? ClaudeColors.income : ClaudeColors.expense;

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ClaudeColors.mutedIcon.withValues(alpha: 0.15)),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: ClaudeColors.accent.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.calendar_month,
              color: ClaudeColors.accent,
              size: 16,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 16,
                    color: ClaudeColors.ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '收入\$${formatCentsAsYuan(incomeCents)}',
                  style: const TextStyle(
                    color: ClaudeColors.income,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                Text(
                  '支出\$${formatCentsAsYuan(expenseCents)}',
                  style: const TextStyle(
                    color: ClaudeColors.expense,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                Text(
                  '總計\$${formatCentsAsYuan(netCents.abs())}',
                  style: TextStyle(
                    color: netColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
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

/// 展開狀態下的月曆格：完整顯示 `month` 那一整個月，頭尾補齊上/下個月的
/// 日期讓每一橫列都是完整的週（灰階顯示、仍可點選）。畫面只固定露出
/// [_maxVisibleRows] 橫列高，月份需要更多橫列（4~6 週）時用上下滑動瀏覽；
/// 第一次顯示或換月份時會自動捲動到能看到「選取日期（沒選就用今天）」
/// 的位置。
class _MonthGrid extends StatefulWidget {
  const _MonthGrid({
    required this.month,
    required this.selectedDay,
    required this.scrollRequest,
    required this.dailyTotals,
    required this.onDaySelected,
  });

  final DateTime month;
  final DateTime? selectedDay;
  // 遞增時代表外部發出了「捲動到目標日期」的明確請求（換月/跳回今天），
  // 純粹點格子選日期不會動到這個值，見 [_CalendarScreenState._scrollRequest]。
  final int scrollRequest;
  final Map<DateTime, _DailyTotal> dailyTotals;
  final ValueChanged<DateTime> onDaySelected;

  @override
  State<_MonthGrid> createState() => _MonthGridState();
}

class _MonthGridState extends State<_MonthGrid> {
  static const _rowHeight = 56.0;
  static const _maxVisibleRows = 4;

  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToRelevantDay());
  }

  @override
  void didUpdateWidget(covariant _MonthGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 只有明確的導覽動作（月份變了，或 scrollRequest 被上層遞增）才捲動；
    // 單純換選取日期（點格子）不會觸發，避免使用者手動滑動月曆後點格子
    // 選日期，畫面又被強制捲回去。
    final targetChanged =
        oldWidget.month.year != widget.month.year ||
        oldWidget.month.month != widget.month.month ||
        oldWidget.scrollRequest != widget.scrollRequest;
    if (targetChanged) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToRelevantDay());
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  /// 找出選取日期（沒選就用今天）落在第幾橫列，超出預設可視的
  /// [_maxVisibleRows] 橫列時，捲動到剛好能看到那一橫列的位置。
  void _scrollToRelevantDay() {
    if (!_scrollController.hasClients) return;
    final dates = _fullMonthGridDates(widget.month);
    final target = widget.selectedDay ?? DateTime.now();
    final index = dates.indexWhere((d) => _isSameDay(d, target));
    if (index == -1) return;

    final row = index ~/ 7;
    if (row < _maxVisibleRows) {
      _scrollController.jumpTo(0);
      return;
    }
    final totalRows = dates.length ~/ 7;
    final maxScrollRow = totalRows - _maxVisibleRows;
    final targetRow = (row - _maxVisibleRows + 1).clamp(0, maxScrollRow);
    _scrollController.jumpTo(targetRow * _rowHeight);
  }

  @override
  Widget build(BuildContext context) {
    final dates = _fullMonthGridDates(widget.month);
    final totalRows = dates.length ~/ 7;
    final visibleRows = totalRows < _maxVisibleRows ? totalRows : _maxVisibleRows;
    final today = DateTime.now();

    return SizedBox(
      height: visibleRows * _rowHeight,
      child: GridView.builder(
        controller: _scrollController,
        padding: EdgeInsets.zero,
        // 固定每列高度（不用預設依欄寬決定的正方形格子），這樣列高只跟著
        // _DayCell 實際內容（日期圓圈＋一行金額）走，不會因為畫面寬高比不同
        // （例如較寬矮的視窗）被拉出超出畫面的高度。
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 7,
          mainAxisExtent: _rowHeight,
        ),
        itemCount: dates.length,
        itemBuilder: (context, index) {
          final date = dates[index];
          final isCurrentMonth =
              date.year == widget.month.year && date.month == widget.month.month;
          final isSelected = _isSameDay(widget.selectedDay, date);
          final isToday = _isSameDay(today, date);
          final total = widget.dailyTotals[date];

          return _DayCell(
            day: date.day,
            weekday: date.weekday,
            isCurrentMonth: isCurrentMonth,
            isSelected: isSelected,
            isToday: isToday,
            incomeCents: total?.incomeCents ?? 0,
            expenseCents: total?.expenseCents ?? 0,
            onTap: () => widget.onDaySelected(date),
          );
        },
      ),
    );
  }
}

bool _isSameDay(DateTime? a, DateTime? b) {
  if (a == null || b == null) return false;
  return a.year == b.year && a.month == b.month && a.day == b.day;
}

/// 把 `month` 那一整個月補齊成完整週次（週日開頭）的日期清單，長度一定
/// 是 7 的倍數（4~6 週）。主月曆的 [_MonthGrid] 跟日期選擇小視窗的
/// [_DayGrid] 共用同一份邏輯。
List<DateTime> _fullMonthGridDates(DateTime month) {
  final firstOfMonth = DateTime(month.year, month.month);
  final startOfGrid = firstOfMonth.subtract(Duration(days: firstOfMonth.weekday % 7));
  final lastOfMonth = DateTime(month.year, month.month + 1, 0);
  final daysAfter = 6 - (lastOfMonth.weekday % 7);
  final totalDays = lastOfMonth.difference(startOfGrid).inDays + 1 + daysAfter;
  return List.generate(totalDays, (i) => startOfGrid.add(Duration(days: i)));
}

/// 收起狀態下顯示的單週橫列，固定在原本月曆格的位置（第一橫列）。
class _WeekRow extends StatelessWidget {
  const _WeekRow({
    required this.dates,
    required this.selectedDay,
    required this.dailyTotals,
    required this.onDaySelected,
  });

  final List<DateTime> dates;
  final DateTime? selectedDay;
  final Map<DateTime, _DailyTotal> dailyTotals;
  final ValueChanged<DateTime> onDaySelected;

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final date in dates)
          Expanded(
            child: _DayCell(
              day: date.day,
              weekday: date.weekday,
              isSelected:
                  selectedDay != null &&
                  selectedDay!.year == date.year &&
                  selectedDay!.month == date.month &&
                  selectedDay!.day == date.day,
              isToday:
                  today.year == date.year &&
                  today.month == date.month &&
                  today.day == date.day,
              incomeCents: dailyTotals[date]?.incomeCents ?? 0,
              expenseCents: dailyTotals[date]?.expenseCents ?? 0,
              alignAmountRows: true,
              onTap: () => onDaySelected(date),
            ),
          ),
      ],
    );
  }
}

class _WeekdayHeader extends StatelessWidget {
  const _WeekdayHeader();

  // index 0 對應週日、index 6 對應週六。
  static const _labels = ['日', '一', '二', '三', '四', '五', '六'];

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < _labels.length; i++)
          Expanded(
            child: Center(
              child: Text(
                '週${_labels[i]}',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: i == 0
                      ? ClaudeColors.expense
                      : i == 6
                      ? ClaudeColors.income
                      : ClaudeColors.mutedIcon,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.weekday,
    required this.isSelected,
    required this.isToday,
    required this.incomeCents,
    required this.expenseCents,
    required this.onTap,
    this.alignAmountRows = false,
    this.isCurrentMonth = true,
  });

  final int day;
  // DateTime.weekday: 1=Mon..7=Sun。
  final int weekday;
  final bool isSelected;
  final bool isToday;
  final int incomeCents;
  final int expenseCents;
  final VoidCallback onTap;
  /// true 時無論當天有沒有交易，都固定保留當日總額那一排的位置（沒有交易
  /// 就留空白），讓同一週橫排的每一格對齊；月曆格維持原本「沒有交易就不
  /// 佔位置」的精簡顯示，只有收起狀態的單週橫列會用到。
  final bool alignAmountRows;
  /// 月曆格填滿 42 格時，上個月/下個月補進來的日期會是 false，用比較淺的
  /// 顏色跟當月日期區分；週橫列不分月份，維持預設 true。
  final bool isCurrentMonth;

  @override
  Widget build(BuildContext context) {
    final isSunday = weekday == 7;
    final isSaturday = weekday == 6;
    final numberColor = isToday
        ? Colors.white
        : !isCurrentMonth
        ? ClaudeColors.mutedIcon.withValues(alpha: 0.4)
        : isSunday
        ? ClaudeColors.expense
        : isSaturday
        ? ClaudeColors.income
        : ClaudeColors.ink;

    final hasData = incomeCents > 0 || expenseCents > 0;
    final netCents = incomeCents - expenseCents;
    final netColor = netCents >= 0 ? ClaudeColors.income : ClaudeColors.expense;

    return InkWell(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.all(2),
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isToday ? ClaudeColors.accent : null,
                border: (isSelected && !isToday)
                    ? Border.all(color: ClaudeColors.accent, width: 1.5)
                    : null,
              ),
              child: Text(
                '$day',
                style: TextStyle(
                  fontSize: 16,
                  color: numberColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (alignAmountRows || hasData)
              Text(
                hasData ? '\$${formatCentsAsYuan(netCents.abs())}' : '',
                style: TextStyle(fontSize: 11, color: netColor),
                overflow: TextOverflow.ellipsis,
              ),
          ],
        ),
      ),
    );
  }
}

class _DayDetailPanel extends StatelessWidget {
  const _DayDetailPanel({
    required this.selectedDay,
    required this.transactions,
    required this.accounts,
    required this.categories,
  });

  final DateTime? selectedDay;
  final List<TransactionEntry> transactions;
  final List<Account> accounts;
  final List<Category> categories;

  @override
  Widget build(BuildContext context) {
    final day = selectedDay;
    if (day == null) {
      return const Center(child: Text('點選上方日期查看當天的收支明細'));
    }
    if (transactions.isEmpty) {
      return Center(child: Text('${day.month}月${day.day}日還沒有任何交易'));
    }
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: transactions.length,
      itemBuilder: (context, index) {
        final transaction = transactions[index];
        return _DayTransactionTile(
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
  }
}

class _DayTransactionTile extends StatelessWidget {
  const _DayTransactionTile({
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
    ];

    final color = switch (transaction.type) {
      TransactionType.income => ClaudeColors.income,
      TransactionType.expense => ClaudeColors.expense,
      TransactionType.transfer => ClaudeColors.mutedIcon,
    };
    final sign = switch (transaction.type) {
      TransactionType.income => '+',
      TransactionType.expense => '-',
      TransactionType.transfer => '',
    };
    final icon = switch (transaction.type) {
      TransactionType.income => Icons.arrow_downward,
      TransactionType.expense => Icons.shopping_bag_outlined,
      TransactionType.transfer => Icons.swap_horiz,
    };

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ClaudeColors.mutedIcon.withValues(alpha: 0.12)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: color.withValues(alpha: 0.15),
                  child: Icon(icon, color: color, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        categoryName ?? subtitleParts.first,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: ClaudeColors.ink,
                        ),
                      ),
                      if (subtitleParts.length > 1 || categoryName != null)
                        Text(
                          subtitleParts.join(' · '),
                          style: const TextStyle(
                            fontSize: 14,
                            color: ClaudeColors.mutedIcon,
                          ),
                        ),
                    ],
                  ),
                ),
                Text(
                  '$sign${formatCentsAsYuan(transaction.amount)} 元',
                  style: TextStyle(color: color, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ),
      ),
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
