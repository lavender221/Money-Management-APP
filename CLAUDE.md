# 理財記帳 APP — 專案總覽

## 專案目標
打造一款個人理財記帳 App，參考 Moze（iOS）的簡潔視覺化記帳體驗，以及財務管家/CWMoney（Android）的細緻帳本功能，取兩者之長。目前專案處於規劃階段，尚未初始化程式碼。

詳細需求見 [docs/PRD.md](docs/PRD.md)，資料結構見 [docs/DATA_MODEL.md](docs/DATA_MODEL.md)，競品分析見 [docs/DESIGN_REFERENCE.md](docs/DESIGN_REFERENCE.md)。

## 技術棧（已決定）
- **框架**：Flutter（單一程式碼庫支援 iOS + Android）
- **狀態管理**：Riverpod
- **本地資料庫**：Drift（基於 SQLite，型別安全、支援 reactive query）
- **架構模式**：Repository pattern，UI 層不直接碰資料庫，透過 Repository 存取 `data/local` 的 DAO

## 資料夾結構（規劃中，尚未建立）
```
lib/
  core/            共用工具、常數、theme
  data/
    models/        Account, Transaction, Category, Budget, RecurringRule...
    repositories/   隔離 DB 實作細節，UI 只依賴這一層
    local/          Drift schema 與 DAO
  features/
    transaction/    記帳核心（新增/編輯/刪除交易）
    account/        多帳戶管理
    budget/         預算追蹤
    calendar_view/  行事曆式記帳檢視（參考 Moze）
    report/         報表與圖表
  shared_widgets/
test/
```
若某個 feature 資料夾的邏輯變複雜（例如週期性交易的排程規則），再於該資料夾下補一份局部 CLAUDE.md 說明該模組特有的慣例，不需要一開始就每個資料夾都放。

## 開發慣例（待專案初始化後補充）
- Lint / format 指令：TBD（`flutter analyze`, `dart format`）
- 測試指令：TBD（`flutter test`）
- Commit 慣例：TBD

## MVP 範圍原則
不做多帳戶轉帳手續費、多幣別換算、分期攤銷等財務管家的深水區功能，先把單帳戶完整記帳流程、分類/標籤、基本預算、月曆檢視做扎實，這些留到 V2。
