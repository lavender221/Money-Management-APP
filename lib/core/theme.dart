import 'package:flutter/material.dart';

/// 參考 Claude 官網（claude.ai）視覺風格抽出的色票：
/// 暖米色底 + 赤陶橘強調色 + 暖黑棕文字，取代預設的 Material 紫色。
class ClaudeColors {
  static const accent = Color(0xFFD97757);
  static const accentDark = Color(0xFFBF5F3F);
  static const cream = Color(0xFFF5F3EE);
  static const ink = Color(0xFF3D3929);
  static const mutedIcon = Color(0xFF8A8478);

  /// 莫蘭迪風格的低飽和紅／綠，取代刺眼的純紅/純綠，用在支出/收入金額上。
  static const expense = Color(0xFFB3604C);
  static const income = Color(0xFF7D8F6E);
}

ThemeData buildAppTheme() {
  final colorScheme = ColorScheme.fromSeed(
    seedColor: ClaudeColors.accent,
    brightness: Brightness.light,
  ).copyWith(primary: ClaudeColors.accent, surface: ClaudeColors.cream);

  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: ClaudeColors.cream,
    appBarTheme: const AppBarTheme(
      backgroundColor: ClaudeColors.cream,
      foregroundColor: ClaudeColors.ink,
      elevation: 0,
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: ClaudeColors.accent,
      foregroundColor: Colors.white,
    ),
  );
}
