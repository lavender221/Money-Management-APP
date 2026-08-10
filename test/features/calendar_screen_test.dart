import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_management_app/data/local/database.dart';
import 'package:money_management_app/data/providers.dart';
import 'package:money_management_app/features/home/home_shell.dart';

Future<void> _settleDatabaseTimers(WidgetTester tester) async {
  // Drift 的 stream 訂閱在 dispose 時會排一個 0 秒的 Timer 才能真正關閉，
  // 這裡先卸載畫面（觸發 dispose）再 pump 一次，讓 Timer 有機會被處理掉，
  // 避免 flutter_test 在測試結束時抓到「pending timer」而誤判失敗。
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(milliseconds: 1));
}

void main() {
  testWidgets(
    'add a transaction today, see it in the day panel, edit it, then delete it',
    (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: const MaterialApp(home: HomeShell()),
        ),
      );
      await tester.pumpAndSettle();

      // 今天已經是預設選取的日期，不會看到「請先選擇日期」的提示。
      expect(find.text('點選上方日期查看當天的收支明細'), findsNothing);

      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();

      await tester.tap(find.text('新增預設帳戶「現金」'));
      await tester.pumpAndSettle();

      // 預設分類一橫列擺 5 個，測試視窗比手機螢幕矮很多，「金額」欄位跟
      // 「新增交易」按鈕會被推到可視範圍外；ensureVisible 得先找到元件
      // 才能捲動過去，所以這裡的 finder 要關掉預設的 skipOffstage，不然
      // 「元件還沒捲進畫面」跟「元件根本找不到」會被當成同一種情況。
      final amountField = find.byKey(
        const Key('amountField'),
        skipOffstage: false,
      );
      await tester.ensureVisible(amountField);
      await tester.enterText(amountField, '123');
      final submitButton = find.widgetWithText(
        ElevatedButton,
        '新增交易',
        skipOffstage: false,
      );
      await tester.ensureVisible(submitButton);
      await tester.tap(submitButton);
      await tester.pumpAndSettle();

      // 因為表單預設日期就是今天，回到月曆後下方明細應該直接看得到這筆交易。
      expect(find.textContaining('123 元'), findsOneWidget);

      await tester.tap(find.textContaining('123 元'));
      await tester.pumpAndSettle();

      expect(find.text('編輯交易'), findsOneWidget);
      await tester.ensureVisible(amountField);
      await tester.enterText(amountField, '456');
      final saveButton = find.text('儲存', skipOffstage: false);
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      expect(find.textContaining('456 元'), findsOneWidget);
      expect(find.textContaining('123 元'), findsNothing);

      await tester.tap(find.textContaining('456 元'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pumpAndSettle();
      await tester.tap(find.text('刪除'));
      await tester.pumpAndSettle();

      expect(find.textContaining('456 元'), findsNothing);

      await _settleDatabaseTimers(tester);
    },
  );
}
