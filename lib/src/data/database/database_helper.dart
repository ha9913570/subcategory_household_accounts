import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/transaction_type.dart';
import 'database_constants.dart';

/// SQLite データベースの初期化・接続管理・テーブル定義・初期データ投入を担うヘルパークラス。
///
/// アプリ全体では通常 [DatabaseHelper.instance] (シングルトン)経由で利用する。
/// テスト時は [DatabaseHelper.forTesting] を使うことで、インメモリDB等に差し替え可能。
class DatabaseHelper {
  DatabaseHelper._([this._databaseFactory, this._customDatabasePath]);

  /// アプリ全体で共有するシングルトンインスタンス
  static final DatabaseHelper instance = DatabaseHelper._();

  /// 単体テスト用に任意の [DatabaseFactory] やパス(例: [inMemoryDatabasePath])を指定するコンストラクタ
  @visibleForTesting
  factory DatabaseHelper.forTesting({
    required DatabaseFactory databaseFactory,
    String databasePath = inMemoryDatabasePath,
  }) {
    return DatabaseHelper._(databaseFactory, databasePath);
  }

  final DatabaseFactory? _databaseFactory;
  final String? _customDatabasePath;

  Database? _database;

  /// オープン済みの [Database] インスタンスを取得する(未接続なら初期化する)。
  Future<Database> get database async {
    if (_database != null && _database!.isOpen) {
      return _database!;
    }
    _database = await _initDatabase();
    return _database!;
  }

  /// データベースファイルの絶対パスを返す。
  Future<String> getDatabaseFilePath() async {
    if (_customDatabasePath != null) {
      return _customDatabasePath;
    }
    final dbDirectory = await getDatabasesPath();
    return p.join(dbDirectory, DatabaseConstants.databaseName);
  }

  /// データベース接続を閉じる。
  Future<void> close() async {
    final db = _database;
    if (db != null && db.isOpen) {
      await db.close();
    }
    _database = null;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabaseFilePath();
    final options = OpenDatabaseOptions(
      version: DatabaseConstants.databaseVersion,
      onConfigure: _onConfigure,
      onCreate: _onCreate,
      // テスト時にインメモリDBが複数テスト間で共有されないよう singleInstance を切り替える
      singleInstance: _databaseFactory == null,
    );

    if (_databaseFactory != null) {
      return _databaseFactory.openDatabase(dbPath, options: options);
    }
    return openDatabase(
      dbPath,
      version: options.version,
      onConfigure: options.onConfigure,
      onCreate: options.onCreate,
    );
  }

  /// データベースを開くたびに最初に実行される設定コールバック。
  ///
  /// SQLite はデフォルトでは外部キー制約が無効になっているため、接続のたびに有効化する必要がある。
  Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  /// データベースファイルが初回作成されたときのみ実行される。
  /// テーブル作成 → インデックス作成 → 初期データ(シード)投入の順に行う。
  Future<void> _onCreate(Database db, int version) async {
    await _createTables(db);
    await _createIndexes(db);
    await _seedInitialData(db);
  }

  /// 全テーブルを作成する。
  /// 外部キーで参照される親テーブルを先に作成する必要があるため、依存順に実行する。
  Future<void> _createTables(Database db) async {
    // 1. 大カテゴリテーブル(支出・収入)
    await db.execute('''
      CREATE TABLE ${DatabaseConstants.tableTransactionTypes} (
        ${DatabaseConstants.colId} INTEGER PRIMARY KEY,
        ${DatabaseConstants.colName} TEXT NOT NULL
      )
    ''');

    // 2. 中カテゴリテーブル(大カテゴリに紐づく)
    // sort_order は「未分類」などで順序を持たせないため NULL 許可
    await db.execute('''
      CREATE TABLE ${DatabaseConstants.tableCategories} (
        ${DatabaseConstants.colId} INTEGER PRIMARY KEY AUTOINCREMENT,
        ${DatabaseConstants.colName} TEXT NOT NULL,
        ${DatabaseConstants.colTransactionTypeId} INTEGER NOT NULL,
        ${DatabaseConstants.colIconName} TEXT NOT NULL,
        ${DatabaseConstants.colColor} TEXT NOT NULL,
        ${DatabaseConstants.colSortOrder} INTEGER,
        UNIQUE (${DatabaseConstants.colTransactionTypeId}, ${DatabaseConstants.colName}),
        FOREIGN KEY (${DatabaseConstants.colTransactionTypeId})
          REFERENCES ${DatabaseConstants.tableTransactionTypes} (${DatabaseConstants.colId})
          ON DELETE RESTRICT
      )
    ''');

    // 3. 小カテゴリテーブル(中カテゴリに紐づく)
    // ON DELETE CASCADE: 中カテゴリが削除された場合、配下の小カテゴリも連動削除する
    await db.execute('''
      CREATE TABLE ${DatabaseConstants.tableSubcategories} (
        ${DatabaseConstants.colId} INTEGER PRIMARY KEY AUTOINCREMENT,
        ${DatabaseConstants.colName} TEXT NOT NULL,
        ${DatabaseConstants.colCategoryId} INTEGER NOT NULL,
        ${DatabaseConstants.colIconName} TEXT NOT NULL,
        ${DatabaseConstants.colSortOrder} INTEGER,
        UNIQUE (${DatabaseConstants.colCategoryId}, ${DatabaseConstants.colName}),
        FOREIGN KEY (${DatabaseConstants.colCategoryId})
          REFERENCES ${DatabaseConstants.tableCategories} (${DatabaseConstants.colId})
          ON DELETE CASCADE
      )
    ''');

    // 4. 金額テーブル
    // category_id は RESTRICT のため、履歴が残る中カテゴリの誤削除を防止する
    // subcategory_id は NULL 許可かつ削除時は SET NULL とし、金額履歴を守る
    await db.execute('''
      CREATE TABLE ${DatabaseConstants.tableTransactions} (
        ${DatabaseConstants.colId} INTEGER PRIMARY KEY AUTOINCREMENT,
        ${DatabaseConstants.colAmount} INTEGER NOT NULL CHECK (${DatabaseConstants.colAmount} >= 0),
        ${DatabaseConstants.colTransactionDate} TEXT NOT NULL,
        ${DatabaseConstants.colCategoryId} INTEGER NOT NULL,
        ${DatabaseConstants.colSubcategoryId} INTEGER,
        ${DatabaseConstants.colMemo} TEXT,
        FOREIGN KEY (${DatabaseConstants.colCategoryId})
          REFERENCES ${DatabaseConstants.tableCategories} (${DatabaseConstants.colId})
          ON DELETE RESTRICT,
        FOREIGN KEY (${DatabaseConstants.colSubcategoryId})
          REFERENCES ${DatabaseConstants.tableSubcategories} (${DatabaseConstants.colId})
          ON DELETE SET NULL
      )
    ''');

    // 5. 固定収支テーブル
    // subcategory_id は NULL 許可(小カテゴリ未選択でも登録可能)
    // execution_month は monthly の場合は NULL、yearly の場合は 1〜12 を格納する
    await db.execute('''
      CREATE TABLE ${DatabaseConstants.tableFixedTransactions} (
        ${DatabaseConstants.colId} INTEGER PRIMARY KEY AUTOINCREMENT,
        ${DatabaseConstants.colAmount} INTEGER NOT NULL CHECK (${DatabaseConstants.colAmount} >= 0),
        ${DatabaseConstants.colCategoryId} INTEGER NOT NULL,
        ${DatabaseConstants.colSubcategoryId} INTEGER,
        ${DatabaseConstants.colMemo} TEXT,
        ${DatabaseConstants.colCycle} TEXT NOT NULL,
        ${DatabaseConstants.colStartDate} TEXT NOT NULL,
        ${DatabaseConstants.colEndDate} TEXT,
        ${DatabaseConstants.colExecutionDay} INTEGER NOT NULL
          CHECK (${DatabaseConstants.colExecutionDay} BETWEEN 1 AND 31),
        ${DatabaseConstants.colExecutionMonth} INTEGER
          CHECK (${DatabaseConstants.colExecutionMonth} IS NULL OR ${DatabaseConstants.colExecutionMonth} BETWEEN 1 AND 12),
        ${DatabaseConstants.colLastGeneratedDate} TEXT,
        FOREIGN KEY (${DatabaseConstants.colCategoryId})
          REFERENCES ${DatabaseConstants.tableCategories} (${DatabaseConstants.colId})
          ON DELETE RESTRICT,
        FOREIGN KEY (${DatabaseConstants.colSubcategoryId})
          REFERENCES ${DatabaseConstants.tableSubcategories} (${DatabaseConstants.colId})
          ON DELETE SET NULL
      )
    ''');

    // 6. 設定テーブル(初期金額・カラーテーマなどの Key-Value ストア)
    await db.execute('''
      CREATE TABLE ${DatabaseConstants.tableAppSettings} (
        ${DatabaseConstants.colKey} TEXT PRIMARY KEY,
        ${DatabaseConstants.colValue} TEXT NOT NULL
      )
    ''');
  }

  /// 検索や集計(カレンダー表示・グラフ集計・カテゴリ絞り込み)を高速化するためのインデックスを作成する。
  Future<void> _createIndexes(Database db) async {
    await db.execute('''
      CREATE INDEX idx_categories_type_order
      ON ${DatabaseConstants.tableCategories} (
        ${DatabaseConstants.colTransactionTypeId},
        ${DatabaseConstants.colSortOrder}
      )
    ''');

    await db.execute('''
      CREATE INDEX idx_subcategories_category_order
      ON ${DatabaseConstants.tableSubcategories} (
        ${DatabaseConstants.colCategoryId},
        ${DatabaseConstants.colSortOrder}
      )
    ''');

    await db.execute('''
      CREATE INDEX idx_transactions_date
      ON ${DatabaseConstants.tableTransactions} (${DatabaseConstants.colTransactionDate})
    ''');

    await db.execute('''
      CREATE INDEX idx_transactions_category
      ON ${DatabaseConstants.tableTransactions} (${DatabaseConstants.colCategoryId})
    ''');

    await db.execute('''
      CREATE INDEX idx_transactions_subcategory
      ON ${DatabaseConstants.tableTransactions} (${DatabaseConstants.colSubcategoryId})
    ''');
  }

  /// 初回起動時に必要なマスタデータ・未分類カテゴリを投入する。
  Future<void> _seedInitialData(Database db) async {
    final batch = db.batch();

    // 1. 大カテゴリ(支出・収入)
    for (final type in TransactionType.values) {
      batch.insert(DatabaseConstants.tableTransactionTypes, {
        DatabaseConstants.colId: type.id,
        DatabaseConstants.colName: type.label,
      });
    }

    // 2. 中カテゴリ(支出・収入それぞれの「未分類」を固定IDで登録)
    batch.insert(DatabaseConstants.tableCategories, {
      DatabaseConstants.colId: DefaultCategoryIds.unclassifiedExpenseCategory,
      DatabaseConstants.colName: '未分類',
      DatabaseConstants.colTransactionTypeId: TransactionType.expense.id,
      DatabaseConstants.colIconName: 'menu',
      DatabaseConstants.colColor: '#303030',
      DatabaseConstants.colSortOrder: null,
    });
    batch.insert(DatabaseConstants.tableCategories, {
      DatabaseConstants.colId: DefaultCategoryIds.unclassifiedIncomeCategory,
      DatabaseConstants.colName: '未分類',
      DatabaseConstants.colTransactionTypeId: TransactionType.income.id,
      DatabaseConstants.colIconName: 'menu',
      DatabaseConstants.colColor: '#303030',
      DatabaseConstants.colSortOrder: null,
    });

    // 3. 小カテゴリ(支出・収入それぞれの「未分類」を固定IDで登録)
    batch.insert(DatabaseConstants.tableSubcategories, {
      DatabaseConstants.colId:
          DefaultCategoryIds.unclassifiedExpenseSubcategory,
      DatabaseConstants.colName: '未分類',
      DatabaseConstants.colCategoryId:
          DefaultCategoryIds.unclassifiedExpenseCategory,
      DatabaseConstants.colIconName: 'menu',
      DatabaseConstants.colSortOrder: null,
    });
    batch.insert(DatabaseConstants.tableSubcategories, {
      DatabaseConstants.colId: DefaultCategoryIds.unclassifiedIncomeSubcategory,
      DatabaseConstants.colName: '未分類',
      DatabaseConstants.colCategoryId:
          DefaultCategoryIds.unclassifiedIncomeCategory,
      DatabaseConstants.colIconName: 'menu',
      DatabaseConstants.colSortOrder: null,
    });

    // 4. 設定テーブルに初期設定を追加
    batch.insert(DatabaseConstants.tableAppSettings, {
      DatabaseConstants.colKey: AppSettingKeys.initialBalance,
      DatabaseConstants.colValue: '0',
    });

    await batch.commit(noResult: true);
  }
}
