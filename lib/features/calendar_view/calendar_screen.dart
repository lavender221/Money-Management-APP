import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/money_format.dart';
import '../../core/theme.dart';
import '../../data/local/database.dart';
import '../../data/local/tables.dart';
import '../../data/providers.dart';
import '../category/category_tag_management_screen.dart';
import '../transaction/transaction_form_screen.dart';

/// 月曆分頁（由 [HomeShell] 當作其中一個分頁掛載）：上方是可切換週次的
/// 月曆（每天顯示收支合計），下方是點選日期後的當天交易明細。展開狀態
/// 固定顯示「選取日期（或今天）所在那一週＋往後 3 週」共 4 橫列；收起後
/// 只顯示第一橫列那一週，其餘空間都讓給明細。底部導覽列跟「新增交易」
/// 按鍵由 [HomeShell] 統一提供。
class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  late DateTime _focusedMonth;
  DateTime? _selectedDay;
  bool _isExpanded = true;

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

  void _changeWeek(int delta) {
    setState(() {
      final newDay = _weekAnchor.add(Duration(days: 7 * delta));
      _selectedDay = newDay;
      _focusedMonth = DateTime(newDay.year, newDay.month);
    });
  }

  void _toggleExpanded() => setState(() => _isExpanded = !_isExpanded);

  /// 點表頭日期時跳出跟「新增交易」表單同一種日曆選擇小視窗（`showDatePicker`），
  /// 選好後月曆會直接跳到那個月份並選取那一天。
  Future<void> _openDatePicker() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDay ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() {
        _focusedMonth = DateTime(picked.year, picked.month);
        _selectedDay = DateTime(picked.year, picked.month, picked.day);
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
              tooltip: '上一週',
              onPressed: () => _changeWeek(-1),
            ),
            InkWell(
              onTap: _openDatePicker,
              child: Text(
                '${headerDate.year}/${headerDate.month}/${headerDate.day}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: ClaudeColors.ink,
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right),
              tooltip: '下一週',
              onPressed: () => _changeWeek(1),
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
              weekAnchor: _weekAnchor,
              selectedDay: _selectedDay,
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
                    fontSize: 14,
                    color: ClaudeColors.ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '收入\$${formatCentsAsYuan(incomeCents)}',
                  style: const TextStyle(
                    color: ClaudeColors.income,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                Text(
                  '支出\$${formatCentsAsYuan(expenseCents)}',
                  style: const TextStyle(
                    color: ClaudeColors.expense,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                Text(
                  '總計\$${formatCentsAsYuan(netCents.abs())}',
                  style: TextStyle(
                    color: netColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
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

/// 展開狀態下的月曆格：不是傳統「整個月」的 6 橫列，而是固定顯示「當週
/// （`weekAnchor` 所在那一週）＋往後 3 週」共 4 橫列，當週固定在第一橫列。
/// 因為只有 4 週高，比原本 6 週的版面矮，用 `shrinkWrap` 讓它只佔實際需要
/// 的高度，把省下來的空間讓給下面的交易明細。
class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.weekAnchor,
    required this.selectedDay,
    required this.dailyTotals,
    required this.onDaySelected,
  });

  final DateTime weekAnchor;
  final DateTime? selectedDay;
  final Map<DateTime, _DailyTotal> dailyTotals;
  final ValueChanged<DateTime> onDaySelected;

  @override
  Widget build(BuildContext context) {
    final startOfWeek = weekAnchor.subtract(Duration(days: weekAnchor.weekday % 7));
    final today = DateTime.now();

    return GridView.builder(
      padding: EdgeInsets.zero,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      // 固定每列高度（不用預設依欄寬決定的正方形格子），這樣列高只跟著
      // _DayCell 實際內容（日期圓圈＋一行金額）走，不會因為畫面寬高比不同
      // （例如較寬矮的視窗）被拉出超出畫面的高度。
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        mainAxisExtent: 56,
      ),
      itemCount: 28,
      itemBuilder: (context, index) {
        final date = startOfWeek.add(Duration(days: index));
        final isCurrentMonth =
            date.year == weekAnchor.year && date.month == weekAnchor.month;
        final isSelected =
            selectedDay != null &&
            selectedDay!.year == date.year &&
            selectedDay!.month == date.month &&
            selectedDay!.day == date.day;
        final isToday =
            today.year == date.year &&
            today.month == date.month &&
            today.day == date.day;
        final total = dailyTotals[date];

        return _DayCell(
          day: date.day,
          weekday: date.weekday,
          isCurrentMonth: isCurrentMonth,
          isSelected: isSelected,
          isToday: isToday,
          incomeCents: total?.incomeCents ?? 0,
          expenseCents: total?.expenseCents ?? 0,
          onTap: () => onDaySelected(date),
        );
      },
    );
  }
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
                  fontSize: 12,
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
                  fontSize: 14,
                  color: numberColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (alignAmountRows || hasData)
              Text(
                hasData ? '\$${formatCentsAsYuan(netCents.abs())}' : '',
                style: TextStyle(fontSize: 9, color: netColor),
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
                            fontSize: 12,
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
