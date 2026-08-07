import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme.dart';
import 'features/home/home_shell.dart';

void main() {
  runApp(const ProviderScope(child: MyApp()));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '理財記帳',
      theme: buildAppTheme(),
      // 讓日期選擇器等內建元件（例如 showDatePicker 跳出的小月曆）顯示
      // 繁體中文，而不是跟著模擬器/裝置預設的英文語系走。
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('zh', 'TW')],
      locale: const Locale('zh', 'TW'),
      home: const HomeShell(),
    );
  }
}
