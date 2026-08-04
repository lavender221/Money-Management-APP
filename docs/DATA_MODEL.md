# 資料模型（草稿）

對應 [PRD.md](PRD.md) 的 MVP 範圍。欄位為初版設計，實作 Drift schema 時可能微調。

## Account（帳戶）
| 欄位 | 型別 | 說明 |
|---|---|---|
| id | int (PK) | |
| name | String | 帳戶名稱，例如「中信信用卡」 |
| type | enum | cash / bank / creditCard / eWallet |
| initialBalance | int | 初始餘額（以分為單位，避免浮點數誤差） |
| currency | String | MVP 固定 "TWD" |
| icon / color | String | UI 顯示用 |
| isArchived | bool | 封存但保留歷史交易 |

## Category（分類）
| 欄位 | 型別 | 說明 |
|---|---|---|
| id | int (PK) | |
| name | String | |
| type | enum | income / expense |
| parentId | int? (FK -> Category.id) | 支援兩層分類，頂層為 null |
| icon / color | String | |

## Tag（標籤）
| 欄位 | 型別 | 說明 |
|---|---|---|
| id | int (PK) | |
| name | String | |
| color | String | |

## Transaction（交易）
| 欄位 | 型別 | 說明 |
|---|---|---|
| id | int (PK) | |
| accountId | int (FK -> Account.id) | |
| toAccountId | int? (FK -> Account.id) | 僅轉帳交易使用 |
| categoryId | int? (FK -> Category.id) | 轉帳交易可為 null |
| type | enum | income / expense / transfer |
| amount | int | 以分為單位 |
| date | DateTime | |
| note | String? | |
| createdAt / updatedAt | DateTime | |

## TransactionTag（多對多關聯）
| 欄位 | 型別 | 說明 |
|---|---|---|
| transactionId | int (FK) | |
| tagId | int (FK) | |

## Budget（預算）
| 欄位 | 型別 | 說明 |
|---|---|---|
| id | int (PK) | |
| categoryId | int (FK -> Category.id) | |
| yearMonth | String | 格式 "2026-08" |
| limitAmount | int | 以分為單位 |

## 關聯圖（文字版）
```
Account 1---N Transaction (accountId)
Account 1---N Transaction (toAccountId, 轉帳用)
Category 1---N Transaction
Category 1---N Category (parentId, 自關聯兩層)
Category 1---N Budget
Transaction N---N Tag (透過 TransactionTag)
```

## V2 預留欄位（暫不實作，設計時保留擴充空間）
- `Transaction.recurringRuleId`：串接週期性交易規則
- `Account.currency` 未來若做多幣別，需搭配 `ExchangeRate` 表
- `Transaction.installmentPlanId`：分期付款串接

## 金額儲存慣例
所有金額欄位一律以**整數分（cents）**儲存，避免浮點數誤差，顯示層再除以 100 並格式化。
