import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_management_app/data/local/database.dart';
import 'package:money_management_app/data/providers.dart';
import 'package:money_management_app/features/category/category_tag_management_screen.dart';

Future<void> _settleDatabaseTimers(WidgetTester tester) async {
  // Drift 的 stream 訂閱在 dispose 時會排一個 0 秒的 Timer 才能真正關閉，
  // 這裡先卸載畫面（觸發 dispose）再 pump 一次，讓 Timer 有機會被處理掉，
  // 避免 flutter_test 在測試結束時抓到「pending timer」而誤判失敗。
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(milliseconds: 1));
}

void main() {
  testWidgets('add, edit, then delete a category', (tester) async {
    // 這裡測的是空清單→新增→編輯→刪除回到空清單，不用預設分類干擾。
    final db = AppDatabase(NativeDatabase.memory(), false);
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: const MaterialApp(home: CategoryTagManagementScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('還沒有任何分類，點右下角「+」新增'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('categoryNameField')), '飲食');
    await tester.tap(find.widgetWithText(TextButton, '新增'));
    await tester.pumpAndSettle();

    expect(find.text('支出'), findsOneWidget);
    expect(find.text('飲食'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('categoryNameField')), '餐飲');
    await tester.tap(find.widgetWithText(TextButton, '儲存'));
    await tester.pumpAndSettle();

    expect(find.text('餐飲'), findsOneWidget);
    expect(find.text('飲食'), findsNothing);

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, '刪除'));
    await tester.pumpAndSettle();

    expect(find.text('還沒有任何分類，點右下角「+」新增'), findsOneWidget);

    await _settleDatabaseTimers(tester);
  });

  testWidgets('add, edit, then delete a tag', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: const MaterialApp(home: CategoryTagManagementScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('標籤'));
    await tester.pumpAndSettle();

    expect(find.text('還沒有任何標籤，點右下角「+」新增'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('tagNameField')), '旅遊');
    await tester.tap(find.widgetWithText(TextButton, '新增'));
    await tester.pumpAndSettle();

    expect(find.text('旅遊'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('tagNameField')), '出差');
    await tester.tap(find.widgetWithText(TextButton, '儲存'));
    await tester.pumpAndSettle();

    expect(find.text('出差'), findsOneWidget);
    expect(find.text('旅遊'), findsNothing);

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, '刪除'));
    await tester.pumpAndSettle();

    expect(find.text('還沒有任何標籤，點右下角「+」新增'), findsOneWidget);

    await _settleDatabaseTimers(tester);
  });
}
