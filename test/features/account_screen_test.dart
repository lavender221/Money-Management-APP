import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_management_app/data/local/database.dart';
import 'package:money_management_app/data/providers.dart';
import 'package:money_management_app/features/account/account_screen.dart';

Future<void> _settleDatabaseTimers(WidgetTester tester) async {
  // Drift 的 stream 訂閱在 dispose 時會排一個 0 秒的 Timer 才能真正關閉，
  // 這裡先卸載畫面（觸發 dispose）再 pump 一次，讓 Timer 有機會被處理掉，
  // 避免 flutter_test 在測試結束時抓到「pending timer」而誤判失敗。
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(milliseconds: 1));
}

void main() {
  testWidgets(
    'add an account, see its balance, rename it, then archive it',
    (tester) async {
      // 這裡測的是空清單→新增→改名→封存回到空清單，不用預設分類干擾。
      final db = AppDatabase(NativeDatabase.memory(), false);
      addTearDown(db.close);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: const MaterialApp(home: AccountScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('還沒有任何帳戶，點右上角「+」新增'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();

      // 帳戶名稱故意跟它的類型標籤（分組標題「現金」）不一樣，不然畫面上
      // 會同時有分組標題跟帳戶列兩個「現金」，find.text 會抓到兩個。
      await tester.enterText(find.byKey(const Key('accountNameField')), '小豬撲滿');
      await tester.enterText(
        find.byKey(const Key('accountBalanceField')),
        '1000',
      );
      await tester.tap(find.widgetWithText(TextButton, '新增'));
      await tester.pumpAndSettle();

      expect(find.text('小豬撲滿'), findsOneWidget);
      // 分組小計跟帳戶列都是 $1000，畫面上會出現兩次。
      expect(find.text('\$1000'), findsAtLeastNWidgets(1));

      await tester.tap(find.text('小豬撲滿'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('accountNameField')), '錢包');
      await tester.tap(find.widgetWithText(TextButton, '儲存'));
      await tester.pumpAndSettle();

      expect(find.text('錢包'), findsOneWidget);
      expect(find.text('小豬撲滿'), findsNothing);

      await tester.tap(find.text('錢包'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('封存這個帳戶'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, '封存'));
      await tester.pumpAndSettle();

      expect(find.text('還沒有任何帳戶，點右上角「+」新增'), findsOneWidget);

      await _settleDatabaseTimers(tester);
    },
  );
}
