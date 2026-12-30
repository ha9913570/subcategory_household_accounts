# データベース設計・実装ドキュメント

このドキュメントでは、本アプリにおける SQLite データベースの構成、各ファイルの役割、処理の流れ、テーブル定義、制約およびテスト方針をまとめています。

---

## 1. 概要・技術構成

- **DB エンジン**: SQLite (端末内ローカル保存・外部送信なし)
- **使用パッケージ**:
  - `sqflite` / `path` (アプリ本体での SQLite 操作・DB パス解決)
  - `sqflite_common_ffi` (`dev_dependencies`。`flutter test` 上でインメモリ SQLite を動作させるために使用)
- **DB ファイル名**: `subcategory_household_accounts.db`
- **スキーマバージョン**: `1`
- **外部キー制約**: DB 接続のたびに `PRAGMA foreign_keys = ON` を実行して有効化

---

## 2. ディレクトリ構成と各ファイルの役割

データベース関連のコードは「レイヤーベース構成」で `lib/src/data/` 配下に集約しています。

```text
lib/src/data/
├── data.dart                                    # データ層のバレルファイル
├── database/                                    # SQLite の基盤処理
│   ├── database_constants.dart                  # テーブル名・カラム名・固定ID・設定キー定数
│   └── database_helper.dart                     # DB 接続管理・DDL・インデックス・初期データ投入
├── models/                                      # テーブルに対応するデータモデル(型定義・Map 変換)
│   ├── transaction_type.dart                    # 大カテゴリ Enum (支出・収入)
│   ├── category.dart                            # 中カテゴリモデル
│   ├── subcategory.dart                         # 小カテゴリモデル
│   ├── budget_transaction.dart                  # 金額(収支)データモデル
│   ├── fixed_transaction.dart                   # 固定収支モデル・周期 Enum
│   └── app_setting.dart                         # アプリ設定モデル
└── repositories/                                # 画面と DB の仲介(CRUD 操作)
    └── household_account_repository.dart        # 全テーブルに対する CRUD 実装

test/src/data/
└── database_helper_test.dart                    # スキーマ・初期データ・制約・CRUD の単体テスト
```

### 各ファイルの詳細な役割

#### `database/` (SQLite 基盤層)
- **`database_constants.dart`**
  - `DatabaseConstants`: DB 名、バージョン、全テーブル名、全カラム名を定数として集約し、SQL や `Map` キーのタイポを防ぎます。
  - `DefaultCategoryIds`: 初期データとして登録される「未分類」中カテゴリ (ID: `1`, `2`) および小カテゴリ (ID: `1`, `2`) の固定 ID を定義します。
  - `AppSettingKeys`: `app_settings` テーブルのキー名 (`initial_balance`, `color_theme`) を定義します。
- **`database_helper.dart`**
  - `DatabaseHelper`: SQLite データベースのライフサイクル管理を担います。
  - アプリ実行時はシングルトン (`DatabaseHelper.instance`) として接続を再利用します。
  - テスト時は `DatabaseHelper.forTesting(...)` 経由で `DatabaseFactory` とインメモリパスを注入でき、本番ファイルに影響を与えずに検証できます。
  - `getDatabaseFilePath()` と `close()` を備えており、将来的な DB ファイルのエクスポート・インポートに対応しやすい構成です。

#### `models/` (モデル層)
各テーブルの 1 レコードを Dart のイミュータブルなオブジェクトとして表現し、DB の `Map<String, Object?>` との相互変換 (`fromMap` / `toMap`) および一部フィールド変更用の `copyWith` を提供します。

- **`transaction_type.dart`**: 大カテゴリ (`expense`: id=1 / 支出, `income`: id=2 / 収入) の Enum。`fromId` で DB 値から安全に復元します。
- **`category.dart`**: 中カテゴリモデル (`id`, `name`, `transactionType`, `iconName`, `color`, `sortOrder`)。
- **`subcategory.dart`**: 小カテゴリモデル (`id`, `name`, `categoryId`, `iconName`, `sortOrder`)。
- **`budget_transaction.dart`**: 金額データモデル (`id`, `amount`, `transactionDate`, `categoryId`, `subcategoryId`, `memo`)。`sqflite` に同名の `Transaction` クラスがあるため衝突を避けて `BudgetTransaction` としています。
- **`fixed_transaction.dart`**: 固定収支モデル (`id`, `amount`, `categoryId`, `subcategoryId`, `memo`, `cycle`, `startDate`, `endDate`, `executionDay`, `executionMonth`, `lastGeneratedDate`) と繰り返し周期 Enum (`FixedTransactionCycle`: `monthly` / `yearly`)。
- **`app_setting.dart`**: Key-Value 形式の設定モデル (`key`, `value`)。

#### `repositories/` (リポジトリ層)
- **`household_account_repository.dart`**
  - 画面側 (Widget / 状態管理) から SQLite を直接意識させないための窓口です。
  - 各テーブルに対する取得・追加・更新・削除メソッドを提供し、中カテゴリ削除時のトランザクション退避処理など、複数テーブルにまたがる整合性制御もここで完結させます。

#### `data.dart` (バレルファイル)
- `database/`, `models/`, `repositories/` 配下の全ファイルを `export` し、画面側からは `import 'package:subcategory_household_accounts/src/data/data.dart';` の 1 行でまとめてインポートできるようにしています。

---

## 3. アーキテクチャと処理の流れ

### 3.1 レイヤー間の依存関係

```mermaid
flowchart LR
    UI["画面層 (lib/src/screens)"] --> Repo["リポジトリ層 (HouseholdAccountRepository)"]
    Repo --> Model["モデル層 (Category / BudgetTransaction 等)"]
    Repo --> Helper["DB 基盤層 (DatabaseHelper)"]
    Helper --> Const["定数定義 (DatabaseConstants)"]
    Helper --> SQLite[("SQLite DBファイル")]
```

- 画面は **必ず `HouseholdAccountRepository` を通じて** データの読み書きを行います。
- SQL やカラム名の知識はデータ層内に閉じ込められているため、UI と DB 実装を疎結合に保てます。

---

### 3.2 DB 接続・初回作成の流れ

最初にリポジトリのメソッドが呼ばれたタイミングで、`DatabaseHelper.database` ゲッターが遅延初期化を行います。

```mermaid
flowchart TD
    A["Repository から _db 取得"] --> B{"_database がオープン済み?"}
    B -- Yes --> C["既存インスタンスを返却"]
    B -- No --> D["_initDatabase() で openDatabase 実行"]
    D --> E["_onConfigure(): PRAGMA foreign_keys = ON"]
    E --> F{"DB ファイルが新規作成?"}
    F -- No --> G["接続完了・Database を返却"]
    F -- Yes --> H["_onCreate() 実行"]
    H --> I["1. _createTables(): 6テーブルを依存順に作成"]
    I --> J["2. _createIndexes(): 検索用インデックスを5つ作成"]
    J --> K["3. _seedInitialData(): Batch でマスタ・未分類を投入"]
    K --> G
```

- **`_onConfigure` が毎回実行される理由**: SQLite は仕様上、接続が切れると外部キー制約の有効設定がリセットされます。`onConfigure` に書くことで、2 回目以降の起動でも確実に `PRAGMA foreign_keys = ON` が効きます。
- **テスト時の独立性**: `DatabaseHelper.forTesting` 使用時は `OpenDatabaseOptions(singleInstance: false)` となるため、複数テスト間でインメモリ DB がキャッシュ共有されず、毎回クリーンな状態で初期化されます。

---

### 3.3 通常の読み書き (CRUD) の流れ

- **読み込み (SELECT)**
  1. `HouseholdAccountRepository` が `db.query(...)` でレコード (`List<Map<String, Object?>>`) を取得
  2. 各モデルの `fromMap` で型安全な Dart オブジェクトへ変換して画面へ返却
- **書き込み (INSERT / UPDATE)**
  1. 画面がモデルインスタンス (または `copyWith` で更新したインスタンス) をリポジトリへ渡す
  2. リポジトリが `model.toMap()` で SQLite 保存用の `Map` へ変換し、`db.insert(...)` / `db.update(...)` を実行
- **設定値の保存 (UPSERT)**
  - `upsertSetting` は `ConflictAlgorithm.replace` を指定しているため、未登録キーなら新規挿入、既存キーなら値の上書きが 1 メソッドで行えます。

#### 中・小カテゴリの並び順制御
「未分類」は `sort_order` が `NULL` ですが、SQLite の `ORDER BY sort_order ASC` はデフォルトで **`NULL` を先頭**に並べます。  
そのため `getCategories` / `getSubcategories` では以下の `ORDER BY` を使い、順番付きカテゴリ (`1, 2, 3...`) を先頭、「未分類 (`NULL`)」を末尾に並べています。

```sql
ORDER BY sort_order IS NULL ASC, sort_order ASC, id ASC
```

---

### 3.4 カテゴリ削除時の処理フロー

カテゴリ削除時は履歴データの整合性を守るため、小カテゴリ・中カテゴリそれぞれ以下のように動作します。

#### 小カテゴリ削除 (`deleteSubcategory`)
1. 削除対象が「未分類」小カテゴリ (ID: `1` または `2`) の場合は `ArgumentError` を投げて拒否
2. `subcategories` テーブルから対象レコードを削除
3. 外部キー制約 `ON DELETE SET NULL` により、紐づく `transactions.subcategory_id` および `fixed_transactions.subcategory_id` が自動的に `NULL` へ更新される

#### 中カテゴリ削除 (`deleteCategory`)
SQLite の外部キー制約だけでは「支出なら ID:1、収入なら ID:2 の未分類へ付け替える」といった条件分岐ができないため、リポジトリ内の **トランザクション (`db.transaction`)** で一括処理しています。

```mermaid
sequenceDiagram
    participant UI as 画面
    participant Repo as HouseholdAccountRepository
    participant DB as SQLite (トランザクション)

    UI->>Repo: deleteCategory(categoryId)
    Note over Repo: 未分類(ID: 1, 2)なら ArgumentError で拒否
    Repo->>DB: BEGIN TRANSACTION
    Repo->>DB: SELECT transaction_type_id FROM categories WHERE id = ?
    Note over Repo: 支出(1)→退避先ID=1 / 収入(2)→退避先ID=2
    Repo->>DB: UPDATE transactions SET category_id = 退避先ID, subcategory_id = NULL WHERE category_id = ?
    Repo->>DB: UPDATE fixed_transactions SET category_id = 退避先ID, subcategory_id = NULL WHERE category_id = ?
    Repo->>DB: DELETE FROM categories WHERE id = ?
    Note over DB: ON DELETE CASCADE により配下の subcategories も自動削除
    Repo->>DB: COMMIT
    Repo-->>UI: 削除件数を返却
```

- すべての更新と削除が 1 つのトランザクション内で実行されるため、途中でエラーが発生してもロールバックされ中途半端な状態になりません。
- DDL 側の `transactions.category_id` / `fixed_transactions.category_id` は `ON DELETE RESTRICT` のまま維持しているため、トランザクションを通さず誤って直接 `DELETE` を実行してもデータ破損を防げます。

---

## 4. テーブル定義・ER 図

### 4.1 ER 図

```mermaid
erDiagram
    transaction_types ||--o{ categories : "1:N (RESTRICT)"
    categories ||--o{ subcategories : "1:N (CASCADE)"
    categories ||--o{ transactions : "1:N (RESTRICT)"
    subcategories |o--o{ transactions : "0..1:N (SET NULL)"
    categories ||--o{ fixed_transactions : "1:N (RESTRICT)"
    subcategories |o--o{ fixed_transactions : "0..1:N (SET NULL)"

    transaction_types {
        INTEGER id PK
        TEXT name
    }
    categories {
        INTEGER id PK
        TEXT name
        INTEGER transaction_type_id FK
        TEXT icon_name
        TEXT color
        INTEGER sort_order
    }
    subcategories {
        INTEGER id PK
        TEXT name
        INTEGER category_id FK
        TEXT icon_name
        INTEGER sort_order
    }
    transactions {
        INTEGER id PK
        INTEGER amount
        TEXT transaction_date
        INTEGER category_id FK
        INTEGER subcategory_id FK
        TEXT memo
    }
    fixed_transactions {
        INTEGER id PK
        INTEGER amount
        INTEGER category_id FK
        INTEGER subcategory_id FK
        TEXT memo
        TEXT cycle
        TEXT start_date
        TEXT end_date
        INTEGER execution_day
        INTEGER execution_month
        TEXT last_generated_date
    }
    app_settings {
        TEXT key PK
        TEXT value
    }
```

---

### 4.2 各テーブル仕様 (作成順・カラム順)

#### 1. 大カテゴリテーブル (`transaction_types`)
| カラム名 | 型 | NULL | 制約 | 説明 |
|---|---|---|---|---|
| `id` | INTEGER |不可| PRIMARY KEY | 固定 ID (`1`: 支出, `2`: 収入) |
| `name` | TEXT |不可| NOT NULL | 大カテゴリ名 |

#### 2. 中カテゴリテーブル (`categories`)
| カラム名 | 型 | NULL | 制約 | 説明 |
|---|---|---|---|---|
| `id` | INTEGER |不可| PRIMARY KEY AUTOINCREMENT | 中カテゴリ ID |
| `name` | TEXT |不可| NOT NULL, UNIQUE(`transaction_type_id`, `name`) | 中カテゴリ名 |
| `transaction_type_id` | INTEGER |不可| NOT NULL, FK → `transaction_types(id)` (`RESTRICT`) | 親の大カテゴリ ID |
| `icon_name` | TEXT |不可| NOT NULL | アイコン識別子 (例: `menu`, `local_dining`) |
| `color` | TEXT |不可| NOT NULL | 表示色コード (例: `#303030`, `#FFFF00`) |
| `sort_order` | INTEGER |可| — | 表示順 (「未分類」は `NULL`) |

#### 3. 小カテゴリテーブル (`subcategories`)
| カラム名 | 型 | NULL | 制約 | 説明 |
|---|---|---|---|---|
| `id` | INTEGER |不可| PRIMARY KEY AUTOINCREMENT | 小カテゴリ ID |
| `name` | TEXT |不可| NOT NULL, UNIQUE(`category_id`, `name`) | 小カテゴリ名 |
| `category_id` | INTEGER |不可| NOT NULL, FK → `categories(id)` (`CASCADE`) | 親の中カテゴリ ID |
| `icon_name` | TEXT |不可| NOT NULL | アイコン識別子 (例: `menu`, `restaurant`) |
| `sort_order` | INTEGER |可| — | 表示順 (「未分類」は `NULL`) |

#### 4. 金額テーブル (`transactions`)
| カラム名 | 型 | NULL | 制約 | 説明 |
|---|---|---|---|---|
| `id` | INTEGER |不可| PRIMARY KEY AUTOINCREMENT | 収支 ID |
| `amount` | INTEGER |不可| NOT NULL, CHECK(`amount >= 0`) | 金額 (円単位の整数) |
| `transaction_date` | TEXT |不可| NOT NULL | 登録日 (`YYYY-MM-DD` 形式) |
| `category_id` | INTEGER |不可| NOT NULL, FK → `categories(id)` (`RESTRICT`) | 中カテゴリ ID (大カテゴリはここから判別) |
| `subcategory_id` | INTEGER |可| FK → `subcategories(id)` (`SET NULL`) | 小カテゴリ ID (未選択時は `NULL`) |
| `memo` | TEXT |可| — | 任意のメモ |

#### 5. 固定収支テーブル (`fixed_transactions`)
| カラム名 | 型 | NULL | 制約 | 説明 |
|---|---|---|---|---|
| `id` | INTEGER |不可| PRIMARY KEY AUTOINCREMENT | 固定収支 ID |
| `amount` | INTEGER |不可| NOT NULL, CHECK(`amount >= 0`) | 金額 (円単位の整数) |
| `category_id` | INTEGER |不可| NOT NULL, FK → `categories(id)` (`RESTRICT`) | 中カテゴリ ID |
| `subcategory_id` | INTEGER |可| FK → `subcategories(id)` (`SET NULL`) | 小カテゴリ ID (未選択時は `NULL`) |
| `memo` | TEXT |可| — | 任意のメモ (例: `音楽サブスク`) |
| `cycle` | TEXT |不可| NOT NULL | 繰り返し周期 (`monthly` / `yearly`) |
| `start_date` | TEXT |不可| NOT NULL | 開始日 (`YYYY-MM-DD` 形式) |
| `end_date` | TEXT |可| — | 終了日 (`YYYY-MM-DD` 形式。無期限は `NULL`) |
| `execution_day` | INTEGER |不可| NOT NULL, CHECK(`1..31`) | 実行日 (1〜31) |
| `execution_month` | INTEGER |可| CHECK(`NULL` または `1..12`) | 実行月 (`monthly` は `NULL`, `yearly` は 1〜12) |
| `last_generated_date` | TEXT |可| — | 最終生成日 (`YYYY-MM-DD` 形式。未生成は `NULL`) |

#### 6. 設定テーブル (`app_settings`)
| カラム名 | 型 | NULL | 制約 | 説明 |
|---|---|---|---|---|
| `key` | TEXT |不可| PRIMARY KEY | 設定キー (例: `initial_balance`, `color_theme`) |
| `value` | TEXT |不可| NOT NULL | 設定値 (文字列) |

---

### 4.3 インデックス一覧

画面表示 (カレンダー・グラフ・統計・カテゴリ一覧) での検索とソートを高速化するため、以下のインデックスを定義しています。

| インデックス名 | 対象テーブル | 対象カラム | 主な用途 |
|---|---|---|---|
| `idx_categories_type_order` | `categories` | `transaction_type_id`, `sort_order` | 大カテゴリ別の中カテゴリ一覧取得 |
| `idx_subcategories_category_order` | `subcategories` | `category_id`, `sort_order` | 中カテゴリ別の小カテゴリ一覧取得 |
| `idx_transactions_date` | `transactions` | `transaction_date` | 日付範囲検索・カレンダー表示・月次集計 |
| `idx_transactions_category` | `transactions` | `category_id` | 中カテゴリ別集計・削除時の退避更新 |
| `idx_transactions_subcategory` | `transactions` | `subcategory_id` | 小カテゴリ別集計・削除時の `SET NULL` |

---

## 5. 初期データ (シードデータ)

DB 初回作成時 (`_onCreate`) に投入されるデータは以下の通りです。

### `transaction_types`
| id | name |
|---:|---|
| 1 | 支出 |
| 2 | 収入 |

### `categories`
| id | name | transaction_type_id | icon_name | color | sort_order |
|---:|---|---:|---|---|---|
| 1 | 未分類 | 1 | menu | #303030 | NULL |
| 2 | 未分類 | 2 | menu | #303030 | NULL |

### `subcategories`
| id | name | category_id | icon_name | sort_order |
|---:|---|---:|---|---|
| 1 | 未分類 | 1 | menu | NULL |
| 2 | 未分類 | 2 | menu | NULL |

### 初期状態で空のテーブル
- `transactions`: 空
- `fixed_transactions`: 空
- `app_settings`: 空 (未登録キーを読み込んだ場合はアプリ側でデフォルト値へフォールバック。例: `getInitialBalance()` は `0` を返却)

---

## 6. モデル・データ表現の設計ポイント

- **日付の保存形式**: `transaction_date`, `start_date`, `end_date`, `last_generated_date` はすべてゼロ埋めした `'YYYY-MM-DD'` 文字列で保存しています。これにより SQLite の文字列比較で `BETWEEN` や `ORDER BY` がそのまま正確かつ高速に機能します。
- **金額の型**: 浮動小数点誤差を避けるため、円単位の `INTEGER` (`int`) かつ `CHECK (amount >= 0)` で管理しています。
- **`copyWith` での `NULL` 上書き**: Dart の通常の `copyWith` では「未指定の `null`」と「意図的に `null` にクリアしたい」を区別できないため、`clearSubcategoryId`, `clearMemo`, `clearSortOrder`, `clearEndDate` などの明示フラグを用意しています。

---

## 7. テスト構成と実行方法

`test/src/data/database_helper_test.dart` では、`sqflite_common_ffi` を使ってインメモリ SQLite を起動し、実 DB と同じ SQL エンジン上で以下を自動検証しています。

1. `PRAGMA table_info` による全 6 テーブルのカラム名・定義順の一致確認
2. 初回作成時の初期データ (大カテゴリ・未分類カテゴリ) および空テーブル (`transactions`, `fixed_transactions`, `app_settings`) の確認
3. 中・小カテゴリ追加時の並び順 (`sort_order` あり → `NULL` の未分類) の確認
4. 外部キー制約の有効性 (存在しない `category_id` の登録拒否)
5. 小カテゴリあり / なし両パターンでの金額データ CRUD 確認
6. 小カテゴリ削除 (`subcategory_id = NULL`)、中カテゴリ削除 (支出/収入それぞれの未分類へ付け替え + 小カテゴリ `NULL` + 配下小カテゴリ削除)、および未分類カテゴリ自身の削除ガード確認
7. 固定収支 (`monthly` / `yearly`) と設定テーブルの読み書き確認

### 検証コマンド

```bash
flutter analyze
flutter test
```

---

## 8. 今後の拡張ポイント

- **スキーマ変更 (マイグレーション)**: リリース後にカラムやテーブルを追加する場合は、`DatabaseConstants.databaseVersion` をインクリメントし、`DatabaseHelper._initDatabase` の `OpenDatabaseOptions` に `onUpgrade` コールバックを追加して `ALTER TABLE` 等を実行します。
- **エクスポート / インポート**:
  - **SQLite ファイル丸ごと出力**: `DatabaseHelper.instance.getDatabaseFilePath()` でファイルパスを取得してコピー・共有できます。復元時は先に `DatabaseHelper.instance.close()` を呼んで接続を閉じてからファイルを差し替えます。
- **リポジトリの分割**: グラフ集計や月別サマリーなどのクエリが増えて `HouseholdAccountRepository` が肥大化してきたら、`repositories/` 配下を `category_repository.dart` / `transaction_repository.dart` / `fixed_transaction_repository.dart` / `settings_repository.dart` のように役割別に分割すると保守しやすくなります。
