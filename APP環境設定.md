# 理財記帳 APP — 環境設定與套件說明

> 本文件用途：記錄專案目前使用的開發工具、套件用途說明（給沒有 Flutter 經驗的人看），以及接下來的開發步驟規劃。內容會隨專案進度更新。

## 一、專案目前狀態總覽

用一句話講：**骨架（資料夾、套件、規劃文件）都已經搭好了，但裡面幾乎是空的** —— 就像蓋房子先把地基跟隔間牆都砌好了，但屋子裡還沒有裝潢、沒有家具。

具體檢查結果：

| 項目 | 狀態 |
|---|---|
| `flutter doctor` | 正常，Android 工具鏈、Chrome 都 OK |
| 模擬器 `money_app_test` | 已建立並可正常啟動（`emulator-5554`） |
| `pubspec.yaml` | 已加入完整技術棧套件（見下方逐一解說） |
| `lib/` 資料夾結構 | 已依照 CLAUDE.md 規劃建好（core / data / features / shared_widgets），**但除了 `.gitkeep` 佔位檔外全是空的** |
| `lib/main.dart` | 還是 `flutter create` 產生的預設「counter 計數器 demo」，尚未改成理財 App |
| `docs/PRD.md` | 已寫好，內容詳細：MVP 7 大功能、與 Moze / 財務管家的功能比較表、V2 才做的項目 |
| `docs/DATA_MODEL.md` | 已寫好：Account / Category / Tag / Transaction / TransactionTag / Budget 六張表的欄位設計 |
| `docs/DESIGN_REFERENCE.md` | ⚠️ CLAUDE.md 有連結到這個檔案，但**檔案實際不存在**（競品分析內容目前寫在 PRD.md 裡） |
| Android `applicationId` | ✅ 已改為 `com.cathyhsu.moneyapp`（原預設值 `com.example.money_management_app`） |
| Release 簽章 | ⚠️ 目前用 debug 金鑰簽章（開發階段沒問題，上架前要換正式金鑰） |
| Git | ⚠️ 專案**完全沒有任何 commit**，所有檔案都是 untracked 狀態 |
| 測試 | 只有 Flutter 預設的 counter demo 測試，跟理財功能無關 |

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
4. `sqlite3_flutter_libs` 版本標記 `+eol`，建議寫 Drift schema 前先確認版本狀況。
5. 目前 0 個 git commit，所有東西都是 untracked —— 建議盡快把目前的骨架做第一次 commit，之後每個階段都有版本歷史可以回溯。

---

## 四、接下來的步驟規劃（建議順序）

**Step 0：小整理（選擇性，建議先做）**
- 把目前骨架做第一次 git commit，當作之後所有開發的基準點
- ~~視需要調整 `applicationId`~~ ✅ 已完成，改為 `com.cathyhsu.moneyapp`

**Step 1：把 `docs/DATA_MODEL.md` 的設計翻譯成 Drift 資料表定義**
- 在 `lib/data/local/` 建立 Account、Category、Tag、Transaction、TransactionTag、Budget 共 6 張表的 Drift Table 定義，以及一個整合用的 `AppDatabase`（`@DriftDatabase` 標註）
- 執行 `dart run build_runner build`，讓 drift_dev 產生對應的 `.g.dart` 程式碼
- 驗證方式：`build_runner` 跑完沒有錯誤訊息，且產生出 `*.g.dart` 檔案

**Step 2：建立 Repository 層**
- 在 `lib/data/repositories/` 幫每張表寫一個對應的 Repository（例如 `AccountRepository`），封裝新增/查詢/修改/刪除，UI 之後只跟這層溝通

**Step 3：串接 Riverpod**
- 建立資料庫 provider、各 Repository provider
- `lib/main.dart` 加上 `ProviderScope` 包住整個 App（目前還是空的 counter demo，這一步之後會開始把它換掉）

**Step 4：打通第一個「垂直切片」功能，驗證整條技術棧**
- 做「新增一筆交易」的最小畫面：使用者輸入金額 → Riverpod provider → Repository → Drift 寫入資料庫 → 畫面即時顯示出來
- 這一步的重點不是做出漂亮 UI，而是確認 UI → 狀態管理 → 資料庫 這條路線真的打通了
- 驗證方式：在 `money_app_test` 模擬器上實際操作，新增一筆交易後重開 App，資料還在，代表資料庫真的有寫入成功

**Step 5：補上第一批測試**
- 針對 Repository / Database 層寫單元測試（放在 `test/`），之後每次加新功能都能比較放心不會弄壞舊功能

**Step 6：依照 PRD 的 MVP 7 大功能逐一往下擴展**
- 交易 CRUD → 分類/標籤管理 → 多帳戶 → 月曆檢視 → 月度預算 → 基礎報表（圓餅圖+趨勢線）→ 密碼鎖/生物辨識 → 深色模式

---

## 驗證方式總結

- Step 1 完成後：跑 `dart run build_runner build`，確認無錯誤且產生 `.g.dart` 檔案
- Step 4 完成後：在 `money_app_test` 模擬器上手動新增一筆交易、關閉 App 再重開，確認資料有持久化保存
- 每個 Step 完成後都跑一次 `flutter analyze`，確保沒有新增的程式碼品質問題
