# 理財記帳 APP — 環境設定與套件說明

> 本文件用途：記錄專案目前使用的開發工具、套件用途說明（給沒有 Flutter 經驗的人看），以及接下來的開發步驟規劃。內容會隨專案進度更新。

## 一、專案目前狀態總覽

用一句話講：**App 首頁已經換成月曆檢視（上 4 成月曆 + 下 6 成當日明細），交易 CRUD、分類/標籤管理都是正式功能並實機驗證過**，接下來依 PRD 逐步擴展多帳戶管理等其餘 MVP 功能。

具體檢查結果：

| 項目 | 狀態 |
|---|---|
| `flutter doctor` | 正常，Android 工具鏈、Chrome 都 OK |
| 模擬器 `money_app_test` | 已建立並可正常啟動（`emulator-5554`） |
| `pubspec.yaml` | 已加入完整技術棧套件（見下方逐一解說） |
| `lib/` 資料夾結構 | 已依照 CLAUDE.md 規劃建好（core / data / features / shared_widgets） |
| Drift 資料表 | ✅ 六張表（Account/Category/Tag/Transaction/TransactionTag/Budget）+ `AppDatabase` 都已寫好，`build_runner` 產生程式碼成功 |
| Repository 層 | ✅ 六張表的 Repository 全部完成，含 `update()`/`delete()`：`AccountRepository`、`TransactionRepository`、`CategoryRepository`、`TagRepository`（以上四個正式功能在用）+ `BudgetRepository`、`TransactionTagRepository`（照同一模板補齊，尚未接上 UI） |
| Riverpod 串接 | ✅ database provider + 所有 repository provider、清單 provider（帳戶/分類/標籤/交易）都已接上，`main.dart` 用 `ProviderScope` 包住 App |
| `lib/main.dart` | ✅ 首頁是正式的月曆畫面（`CalendarScreen`），不再是 counter demo、技術驗證畫面，也不再是純交易清單 |
| 交易 CRUD（Step 6-1） | ✅ `lib/features/transaction/transaction_form_screen.dart`（新增/編輯共用），支援收入/支出/轉帳三種類型、可選分類（含表單內快速新增分類）、可編輯/刪除既有交易。原本的 `transaction_list_screen.dart`（純清單）已被月曆首頁的「當日明細」取代並刪除 |
| 分類/標籤管理（Step 6-2） | ✅ `lib/features/category/category_tag_management_screen.dart`，雙 Tab（分類／標籤），分類支援兩層階層、新增/編輯/刪除，有子分類的分類會擋掉刪除與再設上層；標籤支援新增/編輯/刪除；從月曆首頁 AppBar 的標籤圖示進入 |
| 垂直切片 + CRUD 實機驗證 | ✅ 在 `money_app_test` 模擬器上完整測過：交易的新增/編輯（含快速新增分類）/刪除、強制關閉 App 重開資料還在；分類與標籤各自的新增/刪除、Tab 切換時 FAB 正確換行為 |
| 首頁視覺改版（Claude 風格 + 底部導覽列） | ✅ `lib/core/theme.dart` 定義暖米色+赤陶橘的色票取代預設紫色；`lib/shared_widgets/home_bottom_bar.dart` 是共用的五按鍵底部導覽列（月曆/帳戶 + 中間懸浮語音鍵 + 趨勢/報表），四個非語音按鍵先導到共用的 `ComingSoonScreen` 佔位畫面（月曆已經是真的畫面了，這裡指帳戶/趨勢/報表三個），語音鍵先顯示提示 SnackBar；「新增交易」跟「分類與標籤」放在 AppBar（因為中間位置被語音鍵佔用了） |
| 月曆首頁（使用者直接指定的需求，插隊做的） | ✅ `lib/features/calendar_view/calendar_screen.dart`：上 4 成是可切換年月的月曆格（點標題可跳選任意年月），每天顯示當日收支合計，支出用莫蘭迪磚紅、收入用莫蘭迪灰綠（轉帳不計入）；下 6 成是點選日期後的當天交易明細，可以點進去編輯；預設選取「今天」。後續又依使用者提供的截圖微調排版：日期改成圓形徽章（今天實心／選取空心圈）、週末日期上色、月曆下方加「本月統計」卡片、交易項目改成圓形圖示卡片，配色仍維持 Claude 淺色系 |
| `docs/PRD.md` | 已寫好，內容詳細：MVP 7 大功能、與 Moze / 財務管家的功能比較表、V2 才做的項目 |
| `docs/DATA_MODEL.md` | 已寫好：Account / Category / Tag / Transaction / TransactionTag / Budget 六張表的欄位設計 |
| `docs/DESIGN_REFERENCE.md` | ⚠️ CLAUDE.md 有連結到這個檔案，但**檔案實際不存在**（競品分析內容目前寫在 PRD.md 裡） |
| Android `applicationId` | ✅ 已改為 `com.cathyhsu.moneyapp`（原預設值 `com.example.money_management_app`） |
| Release 簽章 | ⚠️ 目前用 debug 金鑰簽章（開發階段沒問題，上架前要換正式金鑰） |
| Git | ✅ 已完成第一次 commit（骨架階段） |
| 測試 | ✅ 19 個測試全過：6 張表 Repository 各有單元測試（含 `update()`/`delete()`）+ 月曆首頁、分類/標籤管理畫面各自的 widget test，都跑完整的新增/編輯/刪除流程（原本測交易清單的 widget test 已隨畫面刪除，功能改由月曆首頁的測試涵蓋） |

---

## 二、套件/工具逐一說明（白話版）

### 大框架

**Flutter** — 這是整個 App 的「建築工法」。用同一份 Dart 程式碼，可以蓋出 Android 版跟 iOS 版的 App（就像同一張設計圖，可以在不同城市蓋出一樣的房子）。目前我們鎖定先蓋 Android 版。

**Dart** — Flutter 指定要用的程式語言，`.dart` 結尾的檔案都是用這個語言寫的，類似 Java/Kotlin 之於 Android 原生開發的角色。

### 狀態管理

**flutter_riverpod**（套件名：`flutter_riverpod`，底層是 `riverpod`）
- 用途：管理「會變動、畫面需要即時反映」的資料。例如：使用者切換到不同帳戶時，畫面上的餘額要跟著換；新增一筆支出後，月曆上的當日總額要立刻更新。
- 比喻：Riverpod 像是一個「自動通知系統」。你把資料放進去之後，只要資料一變，所有正在顯示這筆資料的畫面都會自動收到通知並重繪，不用你自己寫程式碼去逐一通知每個畫面更新。
- 具體例子：之後會寫一個「目前所有交易紀錄」的 provider，新增一筆交易時，只要更新這個 provider，月曆畫面、報表畫面會自動一起變。

### 本地資料庫

**drift**（執行期套件）+ **drift_dev**（開發期程式碼產生器）
- 用途：把資料存在手機本地的 SQLite 資料庫裡（記帳資料不上雲端，全部存在手機上）。
- 比喻：SQLite 是資料庫引擎本身（像 Excel 底層的儲存格式），但直接手寫 SQL 語法容易打錯字、容易資料型別搞混。Drift 讓你改用 Dart 語言「描述」一張表長什麼樣子（例如 Transaction 表有哪些欄位、型別），然後 `drift_dev` 會自動把「新增一筆、查詢、修改、刪除」的程式碼都生出來，寫錯的機會大幅降低，而且改資料庫結構時編譯器會幫你抓出哪裡忘記改。
- 具體例子：`docs/DATA_MODEL.md` 裡設計好的 Account、Transaction 等 6 張表，之後會直接翻譯成 Drift 的 Table 定義檔。

**build_runner**
- 用途：一個「執行程式碼產生器」的通用工具。`drift_dev` 本身不會自動跑，需要透過 `dart run build_runner build` 這個指令觸發，才會真的把產生出來的程式碼寫進 `.g.dart` 檔案裡。
- 比喻：`drift_dev` 是廚師、`build_runner` 是喊「開飯」的人，沒有它廚師不會主動上菜。

**sqlite3_flutter_libs**
- 用途：手機作業系統本身不一定內建 SQLite 的原生函式庫，這個套件負責把 SQLite 的底層執行檔一起打包進 App，確保 drift 在任何手機上都能真的連上資料庫引擎。
- ⚠️ 備註：目前解析到的版本是 `0.6.0+eol`，`+eol` 代表官方標記這個版本線為 end-of-life（終止維護），建議之後開始寫 Drift schema 前，先確認一下是否有更穩定的後續版本或替代方案，避免踩到已知問題。

**path_provider**
- 用途：手機系統不像電腦一樣可以隨便寫檔案到任意資料夾，每個 App 有自己被允許寫入的專屬資料夾。這個套件負責「問系統」：我可以合法寫檔案的資料夾在哪裡？資料庫檔案最終就會存在這個路徑下。

**path**
- 用途：組合、拆解檔案路徑字串的小工具（例如把資料夾路徑跟檔名接在一起），避免手動用 `+` 拼字串時因為 Windows/Android 斜線符號不同而出錯。

### 其他既有套件

**cupertino_icons** — Flutter 預設帶的 iOS 風格圖示庫（`flutter create` 自動加的，不是特別選的）。

**flutter_lints** — 程式碼風格檢查規則集，執行 `flutter analyze` 時依照這份規則抓出潛在問題（例如變數命名不規範、可能的邏輯錯誤），幫助維持程式碼品質一致。

**flutter_test** — Flutter 內建的測試框架，寫「這段程式碼/這個畫面有沒有照預期運作」的自動化測試會用到。

### 開發工具（非套件，是本機安裝的工具）

**Android SDK / adb / Emulator** — Android SDK 是編譯 Android App 需要的工具箱；`adb` 是電腦跟手機（或模擬器）溝通的橋樑指令；Emulator 就是啟動的 `money_app_test`，一台跑在電腦裡的虛擬手機，可以直接在上面測試 App，不用真的用手機接電腦。

### 架構慣例（不是套件，是寫法規則）

**Repository Pattern**（CLAUDE.md 裡指定的架構模式）
- 用途：畫面（UI）程式碼**不會**直接呼叫 Drift 資料庫，中間一定隔著一層「Repository」。
- 比喻：Repository 像是「櫃檯」，UI 只跟櫃檯說「我要這個月的所有支出」，不需要知道櫃檯背後資料到底存在 SQLite 裡還是未來換成雲端資料庫。這樣以後如果想加雲端同步功能（V2 規劃項目），只要換掉 Repository 背後的實作，UI 完全不用改。

---

## 三、發現的待處理事項（小提醒，非必須馬上做）

1. `docs/DESIGN_REFERENCE.md` 被 CLAUDE.md 連結引用，但檔案不存在 —— 之後要嘛補這份文件，要嘛把 CLAUDE.md 的連結拿掉。
2. ~~Android `applicationId` 還是預設的 `com.example.money_management_app`~~ → 已改成 `com.cathyhsu.moneyapp`（`android/app/build.gradle.kts` 的 `namespace` 與 `applicationId`，以及 `MainActivity.kt` 所在的套件資料夾都已同步更新）。
3. Release build 目前用 debug 金鑰簽章，開發階段正常，上架前才需要處理。
4. `sqlite3_flutter_libs` 版本標記 `+eol`，實測 Drift schema 已可正常讀寫，暫不影響開發；上架前建議再確認一次是否有替代套件。
5. ~~目前 0 個 git commit~~ → 已完成骨架階段的第一次 commit，之後每個 Step 完成後建議都各自 commit 一次。
6. ~~Category / Tag / TransactionTag / Budget 四張表目前只有 Drift schema，還沒有對應的 Repository~~ → 已補齊（見下方 Step 2b）。`CategoryRepository`、`TagRepository` 現在都已經在畫面上被使用並驗證過；`BudgetRepository`、`TransactionTagRepository` 還沒有畫面在用，實際好不好用要等後續做預算功能、交易選標籤功能時才會知道。
7. 目前只有一個帳戶「現金」，轉帳功能（選「到帳戶」）雖然程式邏輯已經寫好且有單元測試覆蓋，但還沒有機會用兩個真實帳戶在畫面上手動測過 —— 等 Step 6 做多帳戶管理時一併驗證。

---

## 四、接下來的步驟規劃（實際執行順序，含調整）

> 原始規劃是 Step 1→2→3→4→5→6 依序做，六張表的 Repository 一次寫完。實際執行時考量到「技術棧還沒驗證前寫的 Repository 很可能要改」，改成：Step 1（全量 schema）→ Step 2a（只做 Account/Transaction 兩個 Repository）→ Step 3a（對應的 Riverpod 串接）→ **Step 4 提前**（打通垂直切片、實機驗證）→ 驗證通過後才回頭做 Step 2b（補齊剩下四張表的 Repository）。下面依「已完成/待辦」呈現目前狀態。

**Step 0：小整理** ✅ 已完成
- 骨架第一次 git commit
- `applicationId` 改為 `com.cathyhsu.moneyapp`

**Step 1：Drift 資料表定義** ✅ 已完成
- `lib/data/local/tables.dart`：Accounts、Categories、Tags、Transactions、TransactionTags、Budgets 六張表 + enum（AccountType/CategoryType/TransactionType）
- `lib/data/local/database.dart`：`AppDatabase`（`@DriftDatabase`），透過 `path_provider` 把 SQLite 檔案存在 App 專屬資料夾
- 已跑過 `dart run build_runner build`，成功產生 `database.g.dart`

**Step 2a：Repository 層（先做兩張表）** ✅ 已完成
- `lib/data/repositories/account_repository.dart`：`watchAll()`（即時監聽帳戶清單）、`add()`（新增帳戶）
- `lib/data/repositories/transaction_repository.dart`：`watchAll()`（依日期新到舊排序）、`add()`（新增交易，金額以分為單位存）

**Step 3a：Riverpod 串接** ✅ 已完成
- `lib/data/providers.dart`：`appDatabaseProvider`、`accountRepositoryProvider`、`transactionRepositoryProvider`
- `lib/main.dart` 用 `ProviderScope` 包住 App，首頁換成 `AddTransactionScreen`

**Step 4：垂直切片驗證（提前執行）** ✅ 已完成並實機驗證
- `lib/features/transaction/add_transaction_screen.dart`：選帳戶（沒有帳戶時可一鍵新增「現金」）→ 輸入金額 → 送出 → 清單即時顯示新交易
- 驗證方式：在 `money_app_test` 模擬器實際操作 → 新增「現金」帳戶 → 記一筆 123 元 → `adb shell am force-stop` 完全關閉 App → 重新啟動 → 帳戶與交易紀錄都還在，確認資料真的寫進 SQLite 硬碟檔案，不是只留在記憶體

**Step 2b：補齊剩下四張表的 Repository** ✅ 已完成
- 照著 `AccountRepository` / `TransactionRepository` 已驗證過的模板（`watchAll()` 即時查詢 + `add()` 新增），補上：
  - `lib/data/repositories/category_repository.dart`
  - `lib/data/repositories/tag_repository.dart`
  - `lib/data/repositories/budget_repository.dart`
  - `lib/data/repositories/transaction_tag_repository.dart`（交易與標籤的多對多關聯表，`add()` 用 `insertOrIgnore` 避免重複關聯報錯）
- `lib/data/providers.dart` 同步補上 `categoryRepositoryProvider`、`tagRepositoryProvider`、`budgetRepositoryProvider`、`transactionTagRepositoryProvider`
- 這四個 Repository 目前**還沒有畫面在用**，正確性會在 Step 6 實際做分類/標籤/預算功能時才會被驗證到

**Step 5：補上第一批測試** ✅ 已完成
- 解法：把 `AppDatabase` 的建構子改成可以注入測試用的連線（`AppDatabase([QueryExecutor? executor])`），測試時傳入 `NativeDatabase.memory()`（記憶體資料庫），完全不用碰 `path_provider` 平台通道，也實測確認這台機器可以直接跑，不需要額外裝 SQLite 原生函式庫
- `test/data/repositories/` 下 6 個檔案，對應六張表各自的 Repository 單元測試（`account_repository_test.dart`、`transaction_repository_test.dart`、`category_repository_test.dart`、`tag_repository_test.dart`、`budget_repository_test.dart`、`transaction_tag_repository_test.dart`）
- `test/widget_test.dart` 改寫成真正的 widget test：用 Riverpod 的 `ProviderScope(overrides: [...])` 把 `appDatabaseProvider` 換成記憶體資料庫，完整跑一次「新增帳戶 → 輸入金額 → 送出 → 畫面顯示」的流程
- 小插曲：widget test 一開始因為 Drift 的 stream 訂閱在畫面 dispose 時會排一個 0 秒的 Timer，跟 flutter_test 嚴格的「測試結束時不能有 pending timer」檢查衝突而失敗；修法是測試結尾先手動卸載畫面、再 `pump` 一次讓那個 Timer 有機會被處理掉
- 驗證方式：`flutter test` 全部 10 個測試通過

**Step 6：依照 PRD 的 MVP 7 大功能逐一往下擴展**（進行中，逐項打勾）

**Step 6-1：交易 CRUD 正式版** ✅ 已完成並實機驗證
- 把原本「技術棧驗證」用的 `add_transaction_screen.dart` 整個換掉，改成兩個正式畫面：
  - `transaction_list_screen.dart`：交易清單，依日期新到舊排序，顯示帳戶/分類/日期/金額（收入綠色、支出紅色、轉帳灰色），空清單有提示文字，右下角 FAB 新增
  - `transaction_form_screen.dart`：新增/編輯共用一個畫面。用 `SegmentedButton` 切換支出/收入/轉帳；選帳戶（沒帳戶時可一鍵新增「現金」）；轉帳時改選「到帳戶」；非轉帳時可選分類、也可在表單內直接打字快速新增分類；金額、日期（`showDatePicker`）、備註；編輯模式多一個刪除鈕（有確認對話框）
- `TransactionRepository` 補上 `update()`（完整覆寫欄位，包含把 `categoryId`/`toAccountId` 清成 null 的情境）跟 `delete()`
- 修了一個小地雷：Drift 的 stream 在 dispose 時排的 0 秒 Timer，跟 flutter_test 的 pending-timer 檢查衝突，解法跟 Step 5 同一招（先卸載畫面、再 pump 一次）
- 驗證方式：`test/widget_test.dart` 走完整流程（新增 → 清單顯示 → 點進去編輯改金額+加分類 → 儲存後清單正確顯示 → 刪除 → 回到空清單）；另外在 `money_app_test` 模擬器上手動操作同一流程一次，包含用「快速新增分類」建立「food」分類並在清單上正確顯示 `food · 日期` 的 subtitle

**Step 6-2：分類/標籤管理畫面** ✅ 已完成並實機驗證
- `lib/features/category/category_tag_management_screen.dart`：單一畫面用 `TabController` 手動控制兩個 Tab（分類／標籤），FAB 共用一個、依目前所在 Tab 決定要開哪個新增對話框（一開始用 `DefaultTabController` + 各 Tab 自己的 `Scaffold`/FAB，widget test 發現兩個 FAB 會同時存在於 widget tree 導致找不到唯一目標，改成單一 Scaffold 才解決）
- 分類：依「支出／收入」分組顯示，支援兩層階層（頂層分類 + 子分類，縮排顯示）；新增/編輯用 `AlertDialog`，可選上層分類（限同類型的頂層分類）；型別（支出/收入）新增後不可更改，避免跨型別的父子關係；有子分類的分類會擋掉刪除、也不能再被設成別人的子分類
- 標籤：單純的名稱 CRUD，`AlertDialog` 新增/編輯
- `CategoryRepository`、`TagRepository` 補上 `update()`/`delete()`
- 從首頁 AppBar 加一個標籤圖示的 `IconButton` 進入這個畫面（首頁換成月曆後，入口跟著搬到 `calendar_screen.dart` 的 AppBar）
- 驗證方式：`test/features/category_tag_management_screen_test.dart` 兩個 widget test（分類、標籤各自跑一輪新增→編輯→刪除）；另外在 `money_app_test` 模擬器上手動測過新增分類、刪除分類、切換 Tab 後 FAB 正確變成「新增標籤」、新增標籤、刪除標籤

**首頁視覺改版：Claude 風格 + 五按鍵底部導覽列**（插隊做的，不算 PRD 編號項目，是使用者直接指定的 UI 需求） ✅ 已完成並實機驗證
- `lib/core/theme.dart`：定義 `ClaudeColors`（暖米色底 `cream`、赤陶橘強調色 `accent`、暖黑棕文字 `ink`、未選取圖示用的 `mutedIcon`），`buildAppTheme()` 取代原本 `main.dart` 裡直接寫死的 `ColorScheme.fromSeed(seedColor: Colors.deepPurple)`
- 首頁底部加 `BottomAppBar`（`CircularNotchedRectangle` 缺口）+ 置中懸浮的語音 `FloatingActionButton`（`floatingActionButtonLocation: centerDocked`），由左到右：月曆、帳戶、（缺口）、趨勢、報表，圖示統一用 `ClaudeColors.mutedIcon`、語音鍵用赤陶橘實心圓角方形。這組導覽列後來（月曆首頁那一輪）抽成 `lib/shared_widgets/home_bottom_bar.dart` 共用元件
- 因為置中位置被語音鍵佔走，原本的「新增交易」FAB 改成 AppBar 左邊的 `+` 圖示按鈕
- 四個非語音按鍵先導到共用的 `lib/shared_widgets/coming_soon_screen.dart`（顯示圖示 + 「OO即將推出」+ 說明文字），語音鍵先顯示 SnackBar「語音記帳功能即將推出，敬請期待！」；等對應功能真的開始做時再把佔位畫面換成真正的功能（月曆已經在下一輪做完了，見下方）
- 踩到的小坑：`_NavIconButton` 一開始圖示+文字的 `Column` 在 `BottomAppBar` 的高度限制下溢出 2px（`RenderFlex overflowed`），把圖示縮小到 22px、拿掉多餘間距後解決
- 驗證方式：`flutter test` 全部通過（含更新既有測試裡因為 FAB 換成語音鍵而需要調整的斷言）；在 `money_app_test` 模擬器上截圖確認配色，並用 `adb shell uiautomator dump` 找出五個按鍵的精確座標逐一點擊，確認月曆/帳戶都能正確導到對應的佔位畫面、語音鍵正確跳出提示

**月曆首頁**（使用者直接指定的需求，插隊做的，等於提前把 PRD 的「行事曆式記帳檢視」做掉了） ✅ 已完成並實機驗證
- App 首頁從交易清單整個換成 `lib/features/calendar_view/calendar_screen.dart`，原本的 `lib/features/transaction/transaction_list_screen.dart`（純交易清單）跟它的 widget test 都已刪除——功能被月曆首頁的「當日明細」面板取代，沒有其他地方在用它了
- 版面上 4 成、下 6 成（`Expanded(flex: 4)` / `Expanded(flex: 6)`）：
  - 上面是月曆格：AppBar 用左右箭頭（`chevron_left`/`chevron_right`）切換月份，標題「2026年8月」可以點擊，跳出年/月下拉選單的 `AlertDialog` 直接跳選任意年月；每天格子顯示日期數字，有交易的日子再疊兩行小字——支出用莫蘭迪磚紅（`ClaudeColors.expense`，`#B3604C`）、收入用莫蘭迪灰綠（`ClaudeColors.income`，`#7D8F6E`），取代預設刺眼的純紅/純綠；轉帳不計入當日合計；今天有橘色外框、選取中的日期有淺橘底色
  - 下面是當天明細：點格子選日期後，下方即時顯示當天所有交易（可以點進去編輯），預設選取「今天」；換月份時會重置成「請選擇日期」的提示
  - AppBar 原本也把「新增交易」「分類與標籤」的入口收在這裡；底部導覽列跟語音鍵後來被抽到 `HomeShell`（見下方「底部導覽列固定」那一輪），AppBar 上的「新增交易」也在更後面一輪被拿掉，現在只留「分類與標籤」，新增交易統一從底部中間的「+」進入
- 踩到的小坑：`ConsumerState<T>` 的 `build()` 方法簽名是 `Widget build(BuildContext context)`（`ref` 直接用 `this.ref` 取得），不是 `ConsumerWidget` 的兩參數 `build(context, ref)` 寫法，一開始寫錯導致 `invalid_override` 編譯錯誤
- 驗證方式：`test/features/calendar_screen_test.dart` 走一輪「新增交易（預設今天）→ 當天明細直接看到 → 點進去編輯改金額 → 儲存 → 刪除」；另外在模擬器上用 `adb shell uiautomator dump` 找精確座標，實測切換月份、點選日期、開年月選擇對話框都正常，且新增的交易正確反映在月曆格子的合計數字上

**月曆首頁視覺微調：仿記帳 App 排版**（使用者提供另一款記帳 App 的深色主題截圖，要求「改成這種頁面排版」，插隊做的） ✅ 已完成並實機驗證
- 先跟使用者確認過範圍：截圖是深色主題，但選擇「只學排版結構、維持現有淺色 Claude 配色」，底部導覽列維持現有 5 個按鍵不變，月曆上方加一張「本月統計」卡片
- `lib/features/calendar_view/calendar_screen.dart` 的調整：
  - 週標頭（`_WeekdayHeader`）改成「週日」～「週六」全稱，週日文字用莫蘭迪磚紅、週六用莫蘭迪灰綠
  - 日期格（`_DayCell`）改成截圖那種「圓形徽章」設計：今天＝赤陶橘實心圓底、白字；選取中（非今天）＝赤陶橘外框空心圓；平日數字維持暖黑棕，但週日的日期數字本身也上磚紅、週六上灰綠（跟總額文字同一套莫蘭迪色，呼應之前「月曆數字顏色都要符合莫蘭迪色系」的要求）
  - 月曆格下方新增 `_MonthlyStatsCard`：顯示「本月統計」＋當月（不含轉帳）支出/收入合計，卡片樣式為白底圓角、赤陶橘圓形小圖示，放在月曆格與當日明細之間，不隨明細清單捲動
  - 當日明細的交易項目（`_DayTransactionTile`）從純文字 `ListTile` 改成白底圓角卡片＋左側圓形圖示 avatar（收入用向下箭頭、支出用購物袋、轉帳用左右箭頭圖示，底色用該筆交易類型對應的莫蘭迪色淡色調），標題顯示分類名稱、副標題顯示帳戶（＋分類），金額維持原本的顏色/正負號規則
- 驗證方式：`flutter analyze`（0 issue）/`flutter test`（19/19，既有測試斷言的文字內容沒變，全部沿用）通過；在 `money_app_test` 模擬器上截圖確認今天（8/7）顯示實心橘圓、點選 8/5 後正確變成空心橘圈選取樣式、本月統計卡片數字（-246 / +0）跟月曆格子上的支出合計一致、當日明細的交易卡片正確顯示圓形圖示與分類/帳戶資訊

**月曆可收起/展開，收起時固定顯示當週**（使用者接著要求「日歷的頁面要跟圖片排版一樣，要可以收起來跟固定當周在第一横列」，插隊做的） ✅ 已完成並實機驗證
- AppBar 新增一顆展開/收起圖示按鈕，`_isExpanded` 狀態預設是展開（維持原本完整月曆格）；後續一輪又依使用者要求把排版調整成「`< 2026年8月 > v/^`」——左右箭頭都靠左（`<` 在最前面、`>` 緊跟在日期後面），圖示放在「下個月/下一週」箭頭之後：展開（月曆檢視）時顯示 `^`（`Icons.expand_less`，提示文字「顯示當週」，點下去會收起），收起（單週檢視）時顯示 `v`（`Icons.expand_more`，提示文字「顯示月曆」，點下去會展開）——用「箭頭指向的方向＝月曆格會展開/收起的方向」來對應圖示
  - 展開時：左右箭頭切月份（`_changeMonth`），跟原本行為一樣
  - 收起時：只顯示「選取日期（沒選就用今天）」所在那一週的單一橫列，固定在原本月曆格的位置（第一橫列）；左右箭頭這時改成切「週」（`_changeWeek`，一次跳 7 天），週跨到下個月時月份標題跟本月統計卡片的數字也會正確跟著換月份
- 技術上把 `_computeDailyTotals` 從「只算 `_focusedMonth` 當月、用日期數字（1~31）當 key」改成「算全部交易、用完整 `DateTime` 當 key」，這樣收起狀態下橫跨月份邊界的那一週（例如月底到下個月初）才能正確查到每天的金額，不會因為只看月份被濾掉
- 使用者接著又指出「週的頁面，日期、收入、支出也都要對齊：第一排日期、第二排支出、第三排收入」——原本 `_DayCell` 的支出/收入文字是「有金額才顯示那一行」，同一週裡如果 A 天只有支出、B 天只有收入，B 天的收入數字會往上補到「第二排」的位置（因為它前面沒有支出行占位），跟 A 天的支出數字疊在同一排、視覺上沒對齊；`_MonthGrid` 的月曆格因為是 `GridView` 固定大小的格子，不會有這個問題，所以只針對收起狀態的單週橫列（`_WeekRow`）修正，`_DayCell` 新增 `alignAmountRows` 參數（月曆格維持預設 `false`、不佔位的精簡顯示；週橫列傳 `true`），設為 `true` 時無論當天有沒有金額，支出/收入兩行永遠都渲染（沒有金額就是空字串，只是保留那一排的高度），這樣同一週每一天的「日期／支出／收入」三排就都會對齊在同一條水平線上
- 踩到的坑：一開始把展開/收起兩種版面共用同一個 `Expanded`，但忘記把收起狀態下唯一的彈性子元件補上跟展開時一致的 `flex: 6`，結果變成展開時上面月曆格拿走 4:1（等於 80:20）的空間比例，把下面當日交易明細擠壓到只剩約 7.6px 高（用 `debugDumpRenderTree()` 才挖出實際高度），畫面上看起來像是「交易明細完全消失」，但其實 widget 都有正常建出來，只是視口太小、`find.textContaining` 這類測試斷言的預設 `skipOffstage` 邏輯會把幾乎沒畫出來的內容當作「不在畫面上」而找不到——補回明確的 `flex: 6` 後測試跟畫面就都正常了
- 另外踩到一個純粹是「重新連上舊的除錯 session」造成的假警訊：`flutter run` 有時會接到前一輪還沒關掉的 App 進程，殘留的選取狀態/視覺殘影會讓人誤以為是新程式碼的 bug；後來用 `adb shell am force-stop` 把 App 徹底關掉、重新 `flutter run` 冷啟動，並且改用「每次只點一下就馬上 `adb shell uiautomator dump` 核對 `content-desc`」的方式驗證（而不是只看截圖），才確認收起/展開、切月/切週、跨月份邊界都完全正確
- 驗證方式：`flutter analyze`（0 issue）/`flutter test`（19/19）通過；模擬器上用 `uiautomator dump` 逐步核對：收起後只剩一列、標題與左右箭頭的 `content-desc` 正確在「顯示當週/顯示月曆」「上個月/上一週」「下個月/下一週」之間切換、收起狀態下點下一週正確從 8/7 跳到 8/14（同月份內）、跨月份也正確更新標題與本月統計數字、展開時圖示是 `^`、收起時是 `v`；另外手動新增一筆只有支出的交易（8/5，-246）跟一筆只有收入的交易（8/7，+500），收起成單週橫列後截圖確認兩天的支出/收入數字分別落在同一排（8/5 收入那排留白、8/7 支出那排留白），沒有互相錯位

**表頭置中、週檢視顯示本週統計、統計卡片改成收入/支出/總額三行**（使用者一次提出三項要求：「`< 2026年8月 >` 整體要置中」「週曆頁面顯示本週統計」「統計方塊訊息：本月總額、收入:、支出:、總額:（顏色維持紅支出綠收入）」） ✅ 已完成並實機驗證
- 表頭置中：原本 `chevron_left` 放在 AppBar 的 `leading`（固定卡在最左邊緣）、`chevron_right` 放在 `actions` 第一個（跟其他圖示擠在右側），日期文字雖然本身用 `centerTitle` 置中，但整組「`< 日期 >`」左右不對稱、視覺上沒有置中的感覺；改成把 `chevron_left`／日期文字／`chevron_right` 三個一起包進 `title` 的 `Row`（`mainAxisSize.min` + `mainAxisAlignment.center`），這樣 `centerTitle` 置中的是整組「`< 日期 >`」，展開/收起切換的 `^`/`v` 圖示跟「分類與標籤」圖示則維持在 `actions`、獨立釘在最右側
- 週檢視顯示本週統計：`build()` 裡新增依 `_isExpanded` 分流的統計計算——展開時沿用原本「篩選 `_focusedMonth` 當月」的算法，收起時改成加總 `_currentWeekDates()` 那 7 天的 `dailyTotals`，兩種情況算出來的 `periodIncomeCents`/`periodExpenseCents` 一起餵給統計卡片，卡片標題也跟著換成「本月總額」或「本週總額」
- 統計卡片改版：原本的 `_MonthlyStatsCard` 改名成通用的 `_StatsCard`（不再限定「月」），數字部分從「兩行沒有文字說明的金額」改成三行有標籤的「收入：X」「支出：Y」「總額：±Z」（總額＝收入−支出，正數補 `+`、負數補 `-`），顏色維持使用者原本就定下的規則：收入綠色（`ClaudeColors.income`）、支出紅色（`ClaudeColors.expense`），總額用中性的暖黑棕（`ClaudeColors.ink`）
- 驗證方式：`flutter analyze`（0 issue）/`flutter test`（19/19）通過；模擬器上截圖確認 AppBar 的「`< 2026年8月 >`」整組置中、`^`/`v` 與標籤圖示留在最右側；展開狀態卡片顯示「本月總額」＋「收入：500」「支出：246」「總額：+254」，收起成單週橫列後卡片正確換成「本週總額」（因為兩筆測試交易剛好都在這週，數字相同，但確認過計算路徑走的是週加總邏輯而非月加總）

**月曆格/週橫列簡化成單一當日總額、統計卡片改成單行排版**（使用者接著要求：「月曆和週曆中改成只顯示日期和當日總額（正的用綠色寫 `$100`、負的用紅色寫 `$100`）」，以及「本月/本週總額方塊改成『2026年8月　收入\$1000(綠) 支出\$200(紅) 總計\$800(綠)』這種排版」） ✅ 已完成並實機驗證
- `_DayCell` 從「支出/收入兩行金額」簡化成「一行當日淨額」：淨額＝當日收入－支出，正數（含 0）用收入的綠色、負數用支出的紅色，格式是 `$` 加絕對值（不再額外加 `+`/`-` 符號，正負完全靠顏色分辨），例如原本 8/5 顯示「-246」變成紅色「\$246」、8/7 顯示「500」變成綠色「\$500」；`alignAmountRows` 參數的用途不變（月曆格沒交易就不佔位、週橫列固定保留那一排讓同一週對齊），只是現在只需要對齊「一排」而不是兩排
- `_StatsCard` 從「圖示+標題在左、收入/支出/總額三行疊在右邊」的直式排版，改成單行橫向排版：日曆圖示 + 期間標籤（展開時是「2026年8月」，跟 AppBar 標題同格式；收起時改成當週日期範圍，新增 `_weekRangeLabel()` 算出「8/2 - 8/8」這種字串）+「收入\$500」（綠）+「支出\$246」（紅）+「總計\$254」（正數綠、負數紅，跟 `_DayCell` 同一套規則），四個項目用 `Row(mainAxisAlignment: spaceBetween)` 平均撐開；文字標籤也從中文冒號「收入：」改成使用者指定的「收入\$」貼著金額寫法，拿掉原本卡片標題「本月總額/本週總額」這種描述性文字，改成直接顯示日期本身
- 驗證方式：`flutter analyze`（0 issue）/`flutter test`（19/19）通過；模擬器上截圖確認月曆格與週橫列都只剩「日期＋一行 `$` 金額」，8/5（純支出）顯示紅色「\$246」、8/7（純收入）顯示綠色「\$500」；統計卡片展開狀態顯示「2026年8月　收入\$500　支出\$246　總計\$254」、收起狀態正確換成「8/2 - 8/8　收入\$500　支出\$246　總計\$254」，顏色都正確

**月曆格填滿 42 格（補上個月/下個月日期）、日期一律粗體**（使用者要求「月曆的日期改成年月日，default是當天日期，月曆顯示範圍是當天日期的月份，要填滿月曆中的每一格日期，不同月份用比較淺的顏色表示，日期改成粗體字」） ✅ 已完成並實機驗證
- 原本 `_MonthGrid` 對不屬於當月的格子（月初前、月底後）直接回傳 `SizedBox.shrink()`，留白格；現在改成每一格都算出真實日期，來源是 Dart `DateTime` 建構子本身就會把超出範圍的日期正規化的特性（例如 `DateTime(2026, 8, 0)` 會自動變成 7 月 31 日、`DateTime(2026, 8, 35)` 會自動變成 9 月 4 日），所以只要把 42 格對應的「day 偏移量」直接丟進 `DateTime(focusedMonth.year, focusedMonth.month, dayOffset)`，不用手動處理上個月有幾天這種進位邏輯，42 格永遠填滿真實日期
- `_DayCell` 新增 `isCurrentMonth` 參數：`_MonthGrid` 算出來的日期如果年/月跟 `focusedMonth` 不同就傳 `false`，日期數字改用比較淺的 `ClaudeColors.mutedIcon`（透明度 0.4），蓋掉原本週日/週六的紅綠配色，一眼就能看出「這是別的月份的日期」；週橫列（`_WeekRow`）不分月份，維持預設的 `true`
- 日期數字的粗體從「只有今天粗體、其他一般字重」改成「不管是不是今天，一律粗體」（`fontWeight: FontWeight.bold`），今天跟選取中的日期改用圓形徽章（實心/空心圈）跟其他日期做區分，粗體只是統一提升整體日期數字的視覺重量
- 驗證方式：`flutter analyze`（0 issue）/`flutter test`（19/19）通過；模擬器上截圖確認 2026 年 8 月的月曆格第一排正確補上 7/26～7/31（淺灰色、粗體），8/1（週六，當月）維持正常的莫蘭迪綠色且同樣粗體，其餘當月日期也都是粗體

**底部導覽列固定、分頁切換不需要返回鍵**（使用者發現「最下方的按鈕是固定的，點進去不用返回鍵」，插隊做的） ✅ 已完成並實機驗證
- 問題根源：原本點底部導覽列的「帳戶/趨勢/報表」是用 `Navigator.push` 整頁跳轉到 `ComingSoonScreen`，所以會蓋掉月曆首頁的底部導覽列跟語音鍵，並多出一個返回鍵才能回去——不是使用者要的「固定分頁」體驗
- 新增 `lib/features/home/home_shell.dart`（`HomeShell`）當作 App 真正的最外層外殼（`main.dart` 的 `home:` 從 `CalendarScreen` 改成 `HomeShell`）：
  - `body` 用 `IndexedStack` 就地切換四個分頁（月曆／帳戶／趨勢／報表），沒被 push 過就不會有返回鍵，且 `IndexedStack` 會保留每個分頁沒顯示時的狀態（例如月曆分頁切到帳戶分頁再切回來，月份/選取日期都還在）
  - 底部導覽列（`HomeBottomBar`）跟中間按鍵都搬到 `HomeShell`，變成四個分頁共用、畫面上永遠固定的東西，不再各自為政（中間按鍵原本是語音鍵，後續一輪改成「+」新增交易，見下方說明）
  - `HomeBottomBar` 新增 `currentIndex` 參數，目前所在分頁的圖示/文字會變成赤陶橘強調色＋粗體，其餘維持灰色，方便看出現在在哪一頁
  - `CalendarScreen` 對應拿掉自己的 `bottomNavigationBar`／FAB／`_goToToday`／`_openComingSoon`，改成單純的分頁內容（只留 `AppBar` + `body`），底部導覽列跟語音鍵改由 `HomeShell` 統一提供
- 驗證方式：`flutter analyze`（0 issue）/`flutter test`（19/19，`calendar_screen_test.dart` 仍直接用 `MaterialApp(home: CalendarScreen())` 單獨測，沒有動到底部導覽列或 FAB 所以不受影響）通過；模擬器上實測點「帳戶」分頁後畫面上沒有出現返回鍵、底部導覽列跟語音鍵仍在原地、「帳戶」圖示變成強調色高亮；再點「月曆」切回去，月曆的月份/選取日期狀態都還在，沒有被重置

**底部中間按鍵：語音鍵改成「+」新增交易，並移到跟其他圖示同一條水平線**（使用者要求「最下方的麥克風往下移到中心點和其他icon在同一水平線上，並把麥克風更改成加號」） ✅ 已完成並實機驗證
- 之前中間的語音鍵是用 `FloatingActionButtonLocation.centerDocked` 懸浮在 `BottomAppBar` 的缺口上，比其他四個圖示高一截；現在拿掉這個懸浮 FAB，把新增按鍵改成 `HomeBottomBar`（`lib/shared_widgets/home_bottom_bar.dart`）內部 `Row` 裡的第五個項目（新元件 `_AddIconButton`），跟其他四個 `_NavIconButton` 排在同一條水平線上，`BottomAppBar` 也拿掉原本配合懸浮 FAB 用的 `CircularNotchedRectangle` 缺口造型
- 圖示從麥克風換成赤陶橘實心圓底的「+」，行為也從「語音記帳即將推出」的提示 SnackBar，改成點一下直接 `Navigator.push` 開啟 `TransactionFormScreen()`；`HomeBottomBar` 因此新增一個 `onAddTap` 參數，由 `HomeShell` 提供實際的導覽邏輯
- 使用者接著再微調一次：圓圈大小要跟「原本的麥克風 FAB 一樣大」（改成 56x56，Flutter FAB 的預設直徑，圖示放大到 28），而且「只有中心線對齊，下方不用有文字」（拿掉原本仿照其他四個按鍵加上的「新增」文字，`_AddIconButton` 不再用 `Column` 包 icon+文字，直接是一個置中的圓形 `Container`，靠 `Row` 本身的垂直置中對齊其他四個按鍵）；同時「刪除原本最上方的 +」，把 `CalendarScreen` AppBar 上原本重複的「新增交易」`IconButton` 拿掉，新增交易的入口統一收斂到底部這顆「+」
- 踩到的小坑：`test/features/calendar_screen_test.dart` 原本是直接掛載裸的 `CalendarScreen`、點它 AppBar 上的「+」來新增交易；AppBar 的「+」拿掉之後，測試改成掛載 `HomeShell`（跟 App 實際執行時的畫面結構一致），改成點底部導覽列的「+」（此時全畫面唯一的 `Icons.add`）
- 驗證方式：`flutter analyze`（0 issue）/`flutter test`（19/19）通過；模擬器上截圖確認 AppBar 上的「+」已經消失、底部圓圈變大且跟其他四個圖示同一水平線、圓圈下方沒有文字，點下去仍正確打開「新增交易」表單畫面

**表頭日期改成年月日、跟著選取的日期同步變化**（使用者要求「最上方的年月->年月日 default是當天日期; 如果使用者點擊月曆中的其他日期，則最上方的年月日也會對應更改」） ✅ 已完成並實機驗證
- AppBar 標題原本只顯示「年月」（`'${_focusedMonth.year}年${_focusedMonth.month}月'`），跟下方選取的日期沒有關聯；現在新增 `headerDate = _selectedDay ?? DateTime(_focusedMonth.year, _focusedMonth.month, 1)`，標題改成 `'${headerDate.year}年${headerDate.month}月${headerDate.day}日'`——預設 `_selectedDay` 就是今天（`initState` 既有邏輯），所以一打開 App 標題就是完整的今天日期；點月曆格/週橫列上任何一天時，既有的 `onDaySelected` 會把 `_selectedDay` 設成那一天，標題因此自動同步更新，不用額外接線
- 切月份（左右箭頭）或用年月選擇器換月/年時，既有邏輯會把 `_selectedDay` 清成 `null`（讓下方明細退回「請選擇日期」的提示），這時標題退回顯示新月份的 1 號，而不是維持切換前的舊日期，避免標題顯示的月份跟月曆格顯示的月份對不上
- 驗證方式：`flutter analyze`（0 issue）/`flutter test`（19/19）通過；模擬器上截圖確認一打開 App 標題顯示今天「2026年8月7日」，點月曆上的 8/5 之後標題正確變成「2026年8月5日」，且 8/5 格子出現選取圈、下方明細正確顯示當天的支出交易

**日期格式改成 `年/月/日`、點日期改用日曆選擇小視窗（中文化）、字體大小統一**（使用者接連提出三點：「1. 改成 2026/8/5 跟 2026/8 不要寫年月日 2. 點 2026/8/5 要出現像是新增交易裡的日曆小視窗，但小視窗中的英文要改成中文 3. 字體大小要一致⋯跟現在『現金』項目的字體一樣大」） ✅ 已完成並實機驗證
- 日期格式：AppBar 表頭從「2026年8月7日」改成「2026/8/7」，`_StatsCard` 展開狀態的期間標籤從「2026年8月」改成「2026/8」（收起狀態的週範圍原本就是「8/2 - 8/8」這種數字格式，不用改）
- 表頭日期選擇器：原本點表頭日期會跳出一個自己刻的「選擇年月」`AlertDialog`（兩個下拉選單，只能選年/月，選完會把 `_selectedDay` 清空）；現在改成呼叫跟「新增交易」表單同一顆 `showDatePicker`（`_openDatePicker()`），選好後直接把 `_focusedMonth` 跳到那個月、`_selectedDay` 設成選到的那一天，體驗跟表單裡的日期欄位一致
- `showDatePicker` 預設語系跟著模擬器/裝置走，原本會整個跳出英文（月份名、星期、`OK`/`CANCEL`）；因為 `main.dart` 的 `MaterialApp` 之前完全沒設定 `localizationsDelegates`，所以加上 `flutter_localizations`（Flutter SDK 內建套件，寫進 `pubspec.yaml` 的 `dependencies`）＋ `GlobalMaterialLocalizations`/`GlobalWidgetsLocalizations`/`GlobalCupertinoLocalizations` 三個 delegate ＋ `supportedLocales`/`locale` 都設成 `Locale('zh', 'TW')`，這是 App 層級的設定，所以「新增交易」表單原本的日期選擇器也一併正確變成中文（「選取日期」「取消」「確定」等），不只是月曆首頁這一顆
- 字體大小：把散落各處、大小不一致（AppBar 標題預設 ~22px、月曆格日期數字 12px、統計卡片文字 13px）統一成跟交易明細卡片上「現金」文字一樣的 14px（Material3 預設 `bodyMedium`）——AppBar 表頭日期文字新增明確的 `fontSize: 14` 樣式、`_DayCell` 的日期數字從 12px 調到 14px（圓形徽章也從 26x26 略放大到 30x30，避免兩位數日期在變大的字級下被裁切）、`_StatsCard` 的期間標籤／收入／支出／總計四個文字都從 13px 調到 14px；交易明細卡片（`_DayTransactionTile`）本來就沒特別設定 `fontSize`，是靠 Flutter Material3 預設的 `bodyMedium`（14px）撐出來的，維持不動即可
- 驗證方式：`flutter analyze`（0 issue）/`flutter test`（19/19）通過；模擬器上截圖確認 AppBar 顯示「2026/8/7」、統計卡片顯示「2026/8」；點表頭日期跳出的日曆小視窗完全是中文（「選取日期」「8月7日 週五」「2026年8月」「日一二三四五六」「取消」「確定」）；用 `uiautomator dump` 精準點選小視窗裡的「12」再按「確定」，月曆正確跳轉並選取 8/12（表頭變「2026/8/12」、格子出現選取圈、下方明細顯示「8月12日還沒有任何交易」）

**再點一次已選取（圈起來）的日期會取消選取並跳回今天**（使用者要求「是要增加在月曆頁面時，點擊紅圈，紅圈消失，且日期會跳回今日」） ✅ 已完成並實機驗證
- 背景：原本 `_MonthGrid`/`_WeekRow` 的 `onDaySelected` 都是單純 `(day) => setState(() => _selectedDay = day)`，不管點哪一天（包括再點一次已經選取中的那天）都只是把 `_selectedDay` 設成同一個值，沒有「取消選取」這個概念——一開始以為使用者回報的是「重複點擊後選取圈會亂跳回今天」的 bug，但在模擬器上用單點/連續快點（5~12 下）、月曆展開/收起兩種畫面都測過都很穩定、無法重現，追問後確認這其實是**新功能需求**：希望能再點一次已選日期來取消選取、回到今天
- 新增 `_onDaySelected(DateTime day)`：先判斷「這天是不是已經被選取中的那一天」且「這天不是今天」，如果兩者都成立（=使用者再點了一次已圈起來、非今天的日期），就把 `_selectedDay`／`_focusedMonth` 都設回今天／今天所在月份；其餘情況（點其他天，或點的剛好就是今天）維持原本「直接選取那一天」的行為。`_MonthGrid`／`_WeekRow` 的 `onDaySelected` 都改成直接傳這個共用方法，取代原本各自寫的 inline `setState`
- 驗證方式：`flutter analyze`（0 issue）/`flutter test`（19/19）通過；模擬器上先點 8/12 選取（出現紅圈），再點一次 8/12，確認紅圈消失、表頭跳回「2026/8/7」、下方明細變回今天的交易；收起成週橫列後重複同樣測試，確認週橫列也正確跳回包含今天的那一週（8/2 - 8/8）並顯示今天的資料

**「新增交易」表單改成參考圖片的一列一列排版**（使用者提供一張其他記帳 App 的「轉帳」畫面截圖，要求「'新增交易'的頁面設計 模仿圖片中的排版」；先前一則「'新增交易'->'新增紀錄' 置中」的訊息被使用者自己中斷取消，未實作） ✅ 已完成並實機驗證
- 參考圖片重點：頂部收入/支出/轉帳三段式分頁、下面每個欄位都是「左邊欄位名稱、右邊值、底部一條細線」的簡潔清單列，不是一格一格的方框輸入框；轉帳時帳戶欄位拆成「由」「至」兩列
- `lib/features/transaction/transaction_form_screen.dart` 新增共用元件 `_FormRow`（左邊固定寬度 64 的灰色欄位名稱 + 右邊內容，底部細線 `Border.bottom`），把原本各自獨立、帶方框的 `TextField`/`DropdownButtonFormField` 全部改成塞進 `_FormRow` 裡、拿掉外框（`InputDecoration(border: InputBorder.none)`），欄位順序也照圖片改成「日期 → 帳戶（轉帳時是由/至）→ 分類 → 金額 → 備註」
- 日期列：新增 `_formatDateRow()` 顯示「2026/8/7（週五）」（年/月/日＋星期，跟前幾輪月曆頁面的日期格式一致），右邊放小calendar 圖示，點整列都能開日期選擇器；圖片中的「時間」「重複」「Fees」都是我們目前還沒做的功能（時間選擇、週期性交易、轉帳手續費——後者 CLAUDE.md 本來就寫明是 V2 才做的深水區功能），沒有硬做半成品的裝飾圖示
- 金額欄位改成右對齊、粗體，貼近圖片中金額靠右的排版慣例；頂部的收入/支出/轉帳 `SegmentedButton` 加上 `showSelectedIcon: false`（拿掉選取打勾圖示，只靠底色標示目前選的分頁，貼近圖片的純色分頁樣式）並撐滿整列寬度
- 快速新增分類的次要欄位（`newCategoryField`＋「+」）維持原本方框樣式（圖片沒有這個功能、是我們獨有的，不強行套用一致的無框樣式）
- 驗證方式：`flutter analyze`（0 issue）/`flutter test`（19/19，`calendar_screen_test.dart` 完整跑過新增/編輯/刪除流程也都正常，代表新排版底層邏輯沒有壞）通過；模擬器上截圖確認新增交易畫面呈現一列一列＋細線分隔的排版、切到「轉帳」正確顯示「由」「至」兩列、金額欄位輸入後正確靠右粗體顯示

**「分類」改成彩色圖示格子**（使用者再提供一張更進階記帳 App 的截圖，要求「改成這種排版」；先確認過圖片裡的商家/單次-週期/發票號碼/隨機碼/拍照/掃碼附件/信用卡回饋試算等元素目前完全沒有對應功能或資料表，使用者選擇這些全部留到 V2，只採用「分類改成彩色圖示格子」這一項） ✅ 已完成並實機驗證
- 分類目前的資料表（`Category`）只有名稱，沒有圖示/顏色欄位，所以新增 `_categoryIcon(String name)`：用關鍵字對應表（飲食/交通/購物/娛樂/醫療...等常見中文分類詞）猜一個大致相符的 `IconData`，對應不到的分類（例如英文名稱或少見詞）就退回預設的 `Icons.label_outline`，不是使用者可自訂圖示；`_categoryColor(int id)` 則是用分類 id 對 8 色色票（沿用 App 既有的 Claude 色系＋幾個新的莫蘭迪色調）取餘數，讓同一個分類每次顯示的顏色都固定不變、不同分類盡量顏色不同
- 新增 `_CategoryIconItem`（彩色圓形圖示 + 底下標籤文字，選取中的分類圓圈會多一圈深色外框、文字變粗），取代原本 `分類` 那一列的 `DropdownButtonFormField`；`transaction_form_screen.dart` 裡用 `Wrap` 把「不選」＋所有符合目前收入/支出類型的分類都排成可換行的格子，取代原本下拉選單一次只看到一個選項的方式，視覺上更接近參考圖片、也更接近 Moze 的分類選取體驗；下面的「快速新增分類」欄位維持原樣不動
- 驗證方式：`flutter analyze`（0 issue）/`flutter test`（19/19，測試流程不觸碰分類選取所以不受影響）通過；模擬器上截圖確認既有的 `food`／`house` 兩個分類正確顯示成不同顏色的圓形圖示（英文名稱對應不到關鍵字，退回預設圖示），點選 `food` 後正確出現深色外框＋粗體標籤的選取樣式

**展開狀態改成固定 4 週、當週在第一橫列，月曆版面隨之縮小**（使用者要求「月曆展示位置default是當周放在第一個橫列，最多展示4周。月曆所占版面可以縮小至符合最多四週的高度」） ✅ 已完成並實機驗證
- 背景：原本展開狀態的 `_MonthGrid` 是傳統「整個月」的 6 橫列（42 格），格子是否對齊「當週」純屬巧合（今天是幾號、落在月曆哪一列完全看當月 1 號是星期幾），例如這次測試時「今天 8/7」實際落在第 2 列，不是第 1 列，不符合使用者要的「當週固定在第一橫列」
- `_MonthGrid` 改吃 `weekAnchor`（沿用既有的 `_weekAnchor` getter：有選日期就跟著選取的日期走，否則跟著今天）取代原本的 `focusedMonth`，格子數從 42 減成 28（4 週），日期範圍從「`weekAnchor` 所在那一週的週日」開始往後排 4 週，讓當週固定在第一橫列；判斷格子要不要用淺色（不同月份）的邏輯也改成跟 `weekAnchor` 所在月份比較，而不是跟月曆表頭選的月份比較
- 因為展開/收起兩種狀態現在都是「以 `weekAnchor` 為準的 N 週視窗」（展開 4 週、收起 1 週），原本表頭 `<`/`>` 在展開狀態是「切換月份」（`_changeMonth`）、收起狀態是「切換週」（`_changeWeek`）兩套邏輯，統一改成兩種狀態都用 `_changeWeek`（一次切一週），`_changeMonth` 已整個移除（不再需要，也避免留下沒人呼叫的死代碼）
- 月曆版面縮小：`_MonthGrid` 原本包在 `Expanded(flex: 4, ...)` 裡、跟下面的統計卡片/交易明細用固定 4:6 比例分配空間；現在拿掉 `Expanded`，`GridView` 改用 `shrinkWrap: true` + 固定的 `mainAxisExtent: 56`（不用預設依欄寬決定的正方形格子高度——寫死高度的原因是：在 `flutter test` 的測試視窗這種寬高比異常的環境下，依欄寬換算出的正方形格子高度可能比實際可用高度還高，導致 `RenderFlex overflowed` 例外，寫死高度後列高只跟 `_DayCell` 實際內容有關，不會受畫面寬高比影響），月曆現在只佔 4 列實際需要的高度，省下來的空間都讓給下面的 `Expanded`（統計卡片＋交易明細）
- 驗證方式：`flutter analyze`（0 issue）/`flutter test`（19/19，過程中先踩到上述 `RenderFlex overflowed` 的測試環境例外，改用固定 `mainAxisExtent` 後排除）通過；模擬器上截圖確認展開狀態預設顯示「8/2 - 8/8」在第一橫列（今天 8/7 落在其中）、往後 3 週共 4 橫列，月曆版面明顯變矮、下方交易明細空間變大；點左箭頭切換一週後正確跳到「7/31」在第一橫列，7 月以外的日期（8 月初）正確變淺色；收起成單週橫列也維持正常運作

**Step 6-4 之後（多帳戶管理 → 月度預算 → 基礎報表 → 密碼鎖/生物辨識 → 深色模式）** ⬜ 待辦

---

## 驗證方式總結

- Step 1 完成後：跑 `dart run build_runner build`，確認無錯誤且產生 `.g.dart` 檔案 —— ✅ 已通過
- Step 4 完成後：在 `money_app_test` 模擬器上手動新增一筆交易、強制關閉 App 再重開，確認資料有持久化保存 —— ✅ 已通過
- Step 5 完成後：跑 `flutter test`，確認全部測試通過 —— ✅ 通過
- Step 6-1 完成後：`flutter test` 全部通過 + 在 `money_app_test` 模擬器上手動走完整個新增/編輯（含快速新增分類）/刪除流程 —— ✅ 通過，實機操作也正常
- Step 6-2 完成後：`flutter test` 全部通過 + 在 `money_app_test` 模擬器上手動測分類與標籤的新增/刪除、Tab 切換 —— ✅ 19/19 測試通過，實機操作也正常
- 首頁視覺改版完成後：`flutter test`/`flutter analyze` 通過 + 在模擬器上用 `uiautomator dump` 找精確座標，逐一點過五個按鍵確認導覽與配色 —— ✅ 通過
- 月曆首頁完成後：`flutter test`（19/19）/`flutter analyze` 通過 + 模擬器上實測切換月份、點選日期、年月選擇對話框、新增交易後月曆格子合計正確更新 —— ✅ 通過
- 月曆首頁視覺微調（仿記帳 App 排版）完成後：`flutter test`（19/19）/`flutter analyze` 通過 + 模擬器截圖確認圓形徽章、本月統計卡片、交易卡片圖示樣式都正確 —— ✅ 通過
- 月曆收起/展開完成後：`flutter test`（19/19）/`flutter analyze` 通過 + 模擬器上用 `uiautomator dump` 逐步核對收起/展開、切月/切週、跨月份邊界都正確 —— ✅ 通過
- 底部導覽列固定、分頁切換不需返回鍵完成後：`flutter test`（19/19）/`flutter analyze` 通過 + 模擬器上實測切到「帳戶」分頁沒有返回鍵、底部導覽列跟語音鍵維持固定、切回「月曆」分頁狀態有保留 —— ✅ 通過
- 底部中間按鍵改成「+」新增交易完成後：`flutter test`（19/19）/`flutter analyze` 通過 + 模擬器截圖確認五個按鍵同一水平線、點「+」正確打開新增交易表單 —— ✅ 通過
- 底部「+」圓圈改回原本 FAB 大小、拿掉文字、刪除 AppBar 上方「+」完成後：`flutter test`（19/19，改用 `HomeShell` 掛載）/`flutter analyze` 通過 + 模擬器截圖確認 AppBar 已無「+」、底部圓圈變大且無文字、功能仍正常 —— ✅ 通過
- 月曆表頭改成 `< 日期 > v/^` 排版完成後：`flutter test`（19/19）/`flutter analyze` 通過 + 模擬器上用 `uiautomator dump` 核對展開時圖示是 `^`（提示「顯示當週」）、收起時是 `v`（提示「顯示月曆」） —— ✅ 通過
- 週橫列日期/支出/收入三排對齊完成後：`flutter test`（19/19）/`flutter analyze` 通過 + 模擬器上手動新增一筆純支出＋一筆純收入交易到同一週，收起後截圖確認兩天的支出/收入數字分別對齊在固定的第二排/第三排 —— ✅ 通過
- 表頭置中／週檢視本週統計／統計卡片三行改版完成後：`flutter test`（19/19）/`flutter analyze` 通過 + 模擬器截圖確認「`< 日期 >`」整組置中、展開/收起分別顯示「本月總額」「本週總額」、卡片正確顯示「收入：」「支出：」「總額：」三行且顏色維持紅支出綠收入 —— ✅ 通過
- 日期格簡化成單一當日總額、統計卡片改單行排版完成後：`flutter test`（19/19）/`flutter analyze` 通過 + 模擬器截圖確認月曆格/週橫列只剩「日期＋`$`金額」（紅支出綠收入）、統計卡片單行顯示「日期/週範圍　收入\$　支出\$　總計\$」且展開/收起都正確 —— ✅ 通過
- 月曆格填滿 42 格＋日期統一粗體完成後：`flutter test`（19/19）/`flutter analyze` 通過 + 模擬器截圖確認月初/月底補上相鄰月份的日期（淺灰色）、當月日期維持原本配色，且所有日期數字都是粗體 —— ✅ 通過
- 表頭改成「年月日」並跟著選取日期同步完成後：`flutter test`（19/19）/`flutter analyze` 通過 + 模擬器截圖確認一開啟 App 標題預設顯示今天完整日期，點選 8/5 後標題正確變成「2026年8月5日」 —— ✅ 通過
- 日期格式改 `年/月/日`、日曆選擇小視窗中文化、字體大小統一完成後：`flutter test`（19/19）/`flutter analyze` 通過 + 模擬器截圖確認表頭「2026/8/7」、統計卡片「2026/8」、點表頭跳出的日曆小視窗全中文，並用 `uiautomator dump` 精準點選小視窗內日期驗證選取/確定流程正確 —— ✅ 通過
- 再點一次已選日期取消選取、跳回今天完成後：`flutter test`（19/19）/`flutter analyze` 通過 + 模擬器上點 8/12 選取再點一次，確認紅圈消失、表頭跳回「2026/8/7」、明細變回今天資料，月曆展開/收起兩種畫面都驗證過 —— ✅ 通過
- 「新增交易」表單改成一列一列排版完成後：`flutter test`（19/19）/`flutter analyze` 通過 + 模擬器截圖確認日期/帳戶/分類/金額/備註都是細線分隔的清單列、切到「轉帳」正確顯示「由」「至」兩列、金額輸入後靠右粗體顯示 —— ✅ 通過
- 「分類」改成彩色圖示格子完成後：`flutter test`（19/19）/`flutter analyze` 通過 + 模擬器截圖確認既有分類正確顯示成不同顏色的圓形圖示、點選後出現深色外框＋粗體標籤的選取樣式 —— ✅ 通過
- 展開狀態改成固定 4 週、當週在第一橫列完成後：`flutter test`（19/19）/`flutter analyze` 通過 + 模擬器截圖確認今天所在那週固定在第一橫列、共 4 橫列、版面明顯變矮，切換一週後正確跳到新的一週、非當月日期正確變淺色，收起成單週橫列也正常 —— ✅ 通過
- 每個 Step 完成後都跑一次 `flutter analyze`，確保沒有新增的程式碼品質問題 —— ✅ 目前無警告
