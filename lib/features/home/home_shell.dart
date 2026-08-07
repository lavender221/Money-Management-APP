import 'package:flutter/material.dart';

import '../../shared_widgets/coming_soon_screen.dart';
import '../../shared_widgets/home_bottom_bar.dart';
import '../calendar_view/calendar_screen.dart';
import '../transaction/transaction_form_screen.dart';

/// App 的最外層外殼：固定的底部導覽列（含中間的新增交易按鍵），四個分頁用
/// [IndexedStack] 就地切換（各分頁狀態會保留），不會 push 新畫面，
/// 所以分頁之間切換不需要、也不會出現返回鍵。
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: const [
          CalendarScreen(),
          ComingSoonScreen(
            title: '帳戶',
            icon: Icons.account_balance_wallet_outlined,
          ),
          ComingSoonScreen(title: '趨勢報表', icon: Icons.show_chart),
          ComingSoonScreen(title: '長條圖報表', icon: Icons.bar_chart_outlined),
        ],
      ),
      bottomNavigationBar: HomeBottomBar(
        currentIndex: _currentIndex,
        onCalendarTap: () => setState(() => _currentIndex = 0),
        onAccountTap: () => setState(() => _currentIndex = 1),
        onAddTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const TransactionFormScreen()),
        ),
        onTrendTap: () => setState(() => _currentIndex = 2),
        onReportTap: () => setState(() => _currentIndex = 3),
      ),
    );
  }
}
