# 理財記帳 APP — 環境設定與套件說明

> 本文件用途：記錄專案目前使用的開發工具、套件用途說明（給沒有 Flutter 經驗的人看），以及接下來的開發步驟規劃。內容會隨專案進度更新。

## 一、專案目前狀態總覽

用一句話講：**技術棧已打通，交易的新增/編輯/刪除（含收入/支出/轉帳三種類型、可選分類）已經是正式功能並實機驗證過**，接下來依 PRD 逐步擴展分類/標籤管理、多帳戶管理、月曆檢視等其餘 MVP 功能。

具體檢查結果：

| 項目 | 狀態 |
|---|---|
| `flutter doctor` | 正常，Android 工具鏈、Chrome 都 OK |
| 模擬器 `money_app_test` | 已建立並可正常啟動（`emulator-5554`） |
| `pubspec.yaml` | 已加入完整技術棧套件（見下方逐一解說） |
| `lib/` 資料夾結構 | 已依照 CLAUDE.md 規劃建好（core / data / features / shared_widgets） |
| Drift 資料表 | ✅ 六張表（Account/Category/Tag/Transaction/TransactionTag/Budget）+ `AppDatabase` 都已寫好，`build_runner` 產生程式碼成功 |
| Repository 層 | ✅ 六張表的 Repository 全部完成：`AccountRepository`、`TransactionRepository`（含 `update()`/`delete()`，正式功能在用）+ `CategoryRepository`（正式功能在用）、`TagRepository`、`BudgetRepository`、`TransactionTagRepository`（照同一模板補齊，尚未接上 UI） |
| Riverpod 串接 | ✅ database provider + 所有 repository provider、清單 provider（帳戶/分類/交易）都已接上，`main.dart` 用 `ProviderScope` 包住 App |
| `lib/main.dart` | ✅ 首頁是正式的交易清單畫面（`TransactionListScreen`），不再是 counter demo 或技術驗證畫面 |
| 交易 CRUD（Step 6 第一項） | ✅ `lib/features/transaction/` 下 `transaction_list_screen.dart`（清單）+ `transaction_form_screen.dart`（新增/編輯共用），支援收入/支出/轉帳三種類型、可選分類（含表單內快速新增分類）、可編輯/刪除既有交易 |
| 垂直切片 + CRUD 實機驗證 | ✅ 在 `money_app_test` 模擬器上完整測過：新增帳戶「現金」→ 記一筆 → 強制關閉 App 重開資料還在 → 編輯交易（含快速新增分類「food」並套用）→ 儲存後清單正確顯示分類 → 刪除交易 → 清單回到空狀態 |
| `docs/PRD.md` | 已寫好，內容詳細：MVP 7 大功能、與 Moze / 財務管家的功能比較表、V2 才做的項目 |
| `docs/DATA_MODEL.md` | 已寫好：Account / Category / Tag / Transaction / TransactionTag / Budget 六張表的欄位設計 |
| `docs/DESIGN_REFERENCE.md` | ⚠️ CLAUDE.md 有連結到這個檔案，但**檔案實際不存在**（競品分析內容目前寫在 PRD.md 裡） |
| Android `applicationId` | ✅ 已改為 `com.cathyhsu.moneyapp`（原預設值 `com.example.money_management_app`） |
| Release 簽章 | ⚠️ 目前用 debug 金鑰簽章（開發階段沒問題，上架前要換正式金鑰） |
| Git | ✅ 已完成第一次 commit（骨架階段） |
| 測試 | ✅ 13 個測試全過：6 張表 Repository 各有單元測試（含 `update()`/`delete()`）+ 1 個 widget test 打通「新增 → 清單顯示 → 編輯 → 刪除」全流程 |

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
6. ~~Category / Tag / TransactionTag / Budget 四張表目前只有 Drift schema，還沒有對應的 Repository~~ → 已補齊（見下方 Step 2b）。其中 `CategoryRepository` 已經在交易表單裡實際被使用並驗證過；`TagRepository`、`BudgetRepository`、`TransactionTagRepository` 還沒有畫面在用，實際好不好用要等後續做標籤/預算功能時才會知道。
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

**Step 6-2 之後（分類/標籤管理畫面 → 多帳戶管理 → 月曆檢視 → 月度預算 → 基礎報表 → 密碼鎖/生物辨識 → 深色模式）** ⬜ 待辦

---

## 驗證方式總結

- Step 1 完成後：跑 `dart run build_runner build`，確認無錯誤且產生 `.g.dart` 檔案 —— ✅ 已通過
- Step 4 完成後：在 `money_app_test` 模擬器上手動新增一筆交易、強制關閉 App 再重開，確認資料有持久化保存 —— ✅ 已通過
- Step 5 完成後：跑 `flutter test`，確認全部測試通過 —— ✅ 通過
- Step 6-1 完成後：`flutter test` 全部通過 + 在 `money_app_test` 模擬器上手動走完整個新增/編輯（含快速新增分類）/刪除流程 —— ✅ 13/13 測試通過，實機操作也正常
- 每個 Step 完成後都跑一次 `flutter analyze`，確保沒有新增的程式碼品質問題 —— ✅ 目前無警告
