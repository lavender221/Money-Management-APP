import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'tables.dart';

part 'database.g.dart';

@DriftDatabase(
  tables: [Accounts, Categories, Tags, Transactions, TransactionTags, Budgets],
)
class AppDatabase extends _$AppDatabase {
  // `seedDefaultCategories` 預設開啟（正式使用情境）；測試想要乾淨、沒有
  // 預設分類的資料庫可以傳 false 關掉，避免每個測試都要多考慮這 7 筆資料。
  AppDatabase([QueryExecutor? executor, this.seedDefaultCategories = true])
      : super(executor ?? _openConnection());

  final bool seedDefaultCategories;

  @override
  int get schemaVersion => 1;

  // 全新安裝時（資料庫檔案第一次建立）預先塞入一組預設分類，讓使用者
  // 一開始記帳就有可以選的項目，不用自己從零新增。之後想增刪分類都可以
  // 在「分類與標籤」畫面自行調整，這裡只負責第一次的初始值。
  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
          if (seedDefaultCategories) {
            await _seedDefaultCategories(this);
          }
        },
      );
}

/// 支出／收入的預設分類：(名稱, icon 識別字串)。icon 字串對應的實際
/// [IconData] 由 UI 層（[transaction_form_screen.dart] 的
/// `_resolveCategoryIcon`）解析，資料庫這邊只存識別字串，不綁死 Flutter
/// 的圖示型別。
const _defaultExpenseCategories = <(String, String)>[
  ('食物', 'restaurant'),
  ('家庭', 'home'),
  ('醫療', 'local_hospital'),
  ('交通', 'directions_car'),
  ('購物', 'shopping_bag'),
];

const _defaultIncomeCategories = <(String, String)>[
  ('公司', 'business_center'),
  ('家教', 'school'),
];

Future<void> _seedDefaultCategories(AppDatabase db) async {
  for (final (name, icon) in _defaultExpenseCategories) {
    await db.into(db.categories).insert(
          CategoriesCompanion.insert(
            name: name,
            type: CategoryType.expense,
            icon: Value(icon),
          ),
        );
  }
  for (final (name, icon) in _defaultIncomeCategories) {
    await db.into(db.categories).insert(
          CategoriesCompanion.insert(
            name: name,
            type: CategoryType.income,
            icon: Value(icon),
          ),
        );
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'money_app.db'));
    return NativeDatabase.createInBackground(file);
  });
}
