import 'package:flutter/material.dart';

import '../core/theme.dart';

/// 首頁固定顯示的底部導覽列：月曆、帳戶、（中間）新增交易、趨勢、報表，
/// 五個按鍵都在同一條水平線上。前四個分頁是切換 [currentIndex]（0~3）
/// 就地顯示，不會 push 新畫面，所以不需要返回鍵；中間的「+」則是直接跳出
/// 新增單筆交易的頁面。
class HomeBottomBar extends StatelessWidget {
  const HomeBottomBar({
    super.key,
    required this.currentIndex,
    required this.onCalendarTap,
    required this.onAccountTap,
    required this.onAddTap,
    required this.onTrendTap,
    required this.onReportTap,
  });

  final int currentIndex;
  final VoidCallback onCalendarTap;
  final VoidCallback onAccountTap;
  final VoidCallback onAddTap;
  final VoidCallback onTrendTap;
  final VoidCallback onReportTap;

  @override
  Widget build(BuildContext context) {
    return BottomAppBar(
      color: ClaudeColors.cream,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _NavIconButton(
            icon: Icons.calendar_month_outlined,
            label: '月曆',
            isActive: currentIndex == 0,
            onTap: onCalendarTap,
          ),
          _NavIconButton(
            icon: Icons.account_balance_wallet_outlined,
            label: '帳戶',
            isActive: currentIndex == 1,
            onTap: onAccountTap,
          ),
          _AddIconButton(onTap: onAddTap),
          _NavIconButton(
            icon: Icons.show_chart,
            label: '趨勢',
            isActive: currentIndex == 2,
            onTap: onTrendTap,
          ),
          _NavIconButton(
            icon: Icons.bar_chart_outlined,
            label: '報表',
            isActive: currentIndex == 3,
            onTap: onReportTap,
          ),
        ],
      ),
    );
  }
}

class _NavIconButton extends StatelessWidget {
  const _NavIconButton({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = isActive ? ClaudeColors.accent : ClaudeColors.mutedIcon;
    return InkWell(
      onTap: onTap,
      customBorder: const StadiumBorder(),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 22, color: color),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                color: color,
                fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 中間的「新增交易」按鍵：圓圈大小跟原本懸浮的語音鍵 FAB 一樣大
/// （56 x 56，Flutter FAB 的預設直徑），只用垂直置中對齊其他四個按鍵，
/// 底下不放文字標籤。
class _AddIconButton extends StatelessWidget {
  const _AddIconButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: 56,
        height: 56,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          color: ClaudeColors.accent,
          shape: BoxShape.circle,
        ),
        child: const Icon(Icons.add, size: 28, color: Colors.white),
      ),
    );
  }
}
