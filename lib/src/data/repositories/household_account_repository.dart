import 'package:sqflite/sqflite.dart';

import '../database/database_constants.dart';
import '../database/database_helper.dart';
import '../models/app_setting.dart';
import '../models/budget_transaction.dart';
import '../models/category.dart';
import '../models/fixed_transaction.dart';
import '../models/subcategory.dart';
import '../models/transaction_type.dart';

/// SQLite に対する基本的な CRUD 操作をまとめたリポジトリのベース実装。
///
/// 画面側(Widget / ViewModel / Notifier 等)から直接 SQL を書かずに済むよう、
/// テーブル操作をメソッドとして切り出している。
/// 機能が増えたらカテゴリ用・収支用などでリポジトリを分割して拡張するのもおすすめ。
class HouseholdAccountRepository {
  HouseholdAccountRepository({DatabaseHelper? databaseHelper})
    : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _databaseHelper;

  Future<Database> get _db => _databaseHelper.database;

  // ===========================================================================
  // 中カテゴリ (categories)
  // ===========================================================================

  /// 指定した大カテゴリ(支出 or 収入)に属する中カテゴリ一覧を取得する。
  /// 順番(sort_order)が設定されているものを先頭に並べ、NULL(「未分類」)を末尾に配置する。
  Future<List<Category>> getCategories({
    required TransactionType transactionType,
  }) async {
    final db = await _db;
    final rows = await db.query(
      DatabaseConstants.tableCategories,
      where: '${DatabaseConstants.colTransactionTypeId} = ?',
      whereArgs: [transactionType.id],
      // SQLite は ASC で NULL を先頭に並べるため、IS NULL ASC で NULL を後ろに回す
      orderBy:
          '${DatabaseConstants.colSortOrder} IS NULL ASC, '
          '${DatabaseConstants.colSortOrder} ASC, '
          '${DatabaseConstants.colId} ASC',
    );
    return rows.map(Category.fromMap).toList();
  }

  /// 中カテゴリを新規追加し、採番された ID を返す。
  Future<int> insertCategory(Category category) async {
    final db = await _db;
    return db.insert(DatabaseConstants.tableCategories, category.toMap());
  }

  /// 中カテゴリを更新し、更新された行数を返す。
  Future<int> updateCategory(Category category) async {
    final id = category.id;
    if (id == null) {
      throw ArgumentError('更新対象の Category に id が設定されていません。');
    }
    final db = await _db;
    return db.update(
      DatabaseConstants.tableCategories,
      category.toMap(),
      where: '${DatabaseConstants.colId} = ?',
      whereArgs: [id],
    );
  }

  /// 中カテゴリを削除する。
  ///
  /// 紐づく金額データおよび固定収支の中カテゴリを、同じ大カテゴリ(支出/収入)の「未分類」へ
  /// 付け替え、小カテゴリはすべて NULL に更新したうえで中カテゴリを削除する。
  /// 配下の小カテゴリ定義自体は外部キー制約(ON DELETE CASCADE)により連動削除される。
  /// なお、「未分類」カテゴリ自体は退避先として必須のため削除できない。
  Future<int> deleteCategory(int categoryId) async {
    if (categoryId == DefaultCategoryIds.unclassifiedExpenseCategory ||
        categoryId == DefaultCategoryIds.unclassifiedIncomeCategory) {
      throw ArgumentError('「未分類」中カテゴリは削除できません。');
    }

    final db = await _db;
    return db.transaction((txn) async {
      // 削除対象の中カテゴリが支出・収入のどちらに属するかを取得し、付け替え先の「未分類」IDを決定する
      final rows = await txn.query(
        DatabaseConstants.tableCategories,
        columns: [DatabaseConstants.colTransactionTypeId],
        where: '${DatabaseConstants.colId} = ?',
        whereArgs: [categoryId],
        limit: 1,
      );
      if (rows.isEmpty) {
        return 0;
      }

      final type = TransactionType.fromId(
        rows.first[DatabaseConstants.colTransactionTypeId] as int,
      );
      final unclassifiedCategoryId = switch (type) {
        TransactionType.expense =>
          DefaultCategoryIds.unclassifiedExpenseCategory,
        TransactionType.income => DefaultCategoryIds.unclassifiedIncomeCategory,
      };

      // 金額テーブル・固定収支テーブルの該当レコードを「未分類」へ退避し、小カテゴリを NULL にする
      final fallbackValues = <String, Object?>{
        DatabaseConstants.colCategoryId: unclassifiedCategoryId,
        DatabaseConstants.colSubcategoryId: null,
      };
      await txn.update(
        DatabaseConstants.tableTransactions,
        fallbackValues,
        where: '${DatabaseConstants.colCategoryId} = ?',
        whereArgs: [categoryId],
      );
      await txn.update(
        DatabaseConstants.tableFixedTransactions,
        fallbackValues,
        where: '${DatabaseConstants.colCategoryId} = ?',
        whereArgs: [categoryId],
      );

      // 参照が外れた状態で中カテゴリを削除(配下の subcategories は ON DELETE CASCADE で自動削除)
      return txn.delete(
        DatabaseConstants.tableCategories,
        where: '${DatabaseConstants.colId} = ?',
        whereArgs: [categoryId],
      );
    });
  }

  // ===========================================================================
  // 小カテゴリ (subcategories)
  // ===========================================================================

  /// 指定した中カテゴリに属する小カテゴリ一覧を取得する。
  /// 順番(sort_order)が設定されているものを先頭に並べ、NULL(「未分類」)を末尾に配置する。
  Future<List<Subcategory>> getSubcategories({required int categoryId}) async {
    final db = await _db;
    final rows = await db.query(
      DatabaseConstants.tableSubcategories,
      where: '${DatabaseConstants.colCategoryId} = ?',
      whereArgs: [categoryId],
      orderBy:
          '${DatabaseConstants.colSortOrder} IS NULL ASC, '
          '${DatabaseConstants.colSortOrder} ASC, '
          '${DatabaseConstants.colId} ASC',
    );
    return rows.map(Subcategory.fromMap).toList();
  }

  /// 小カテゴリを新規追加し、採番された ID を返す。
  Future<int> insertSubcategory(Subcategory subcategory) async {
    final db = await _db;
    return db.insert(DatabaseConstants.tableSubcategories, subcategory.toMap());
  }

  /// 小カテゴリを更新し、更新された行数を返す。
  Future<int> updateSubcategory(Subcategory subcategory) async {
    final id = subcategory.id;
    if (id == null) {
      throw ArgumentError('更新対象の Subcategory に id が設定されていません。');
    }
    final db = await _db;
    return db.update(
      DatabaseConstants.tableSubcategories,
      subcategory.toMap(),
      where: '${DatabaseConstants.colId} = ?',
      whereArgs: [id],
    );
  }

  /// 小カテゴリを物理削除する。
  /// 紐づく金額データ・固定収支の `subcategory_id` は外部キー制約(ON DELETE SET NULL)により自動で NULL になる。
  Future<int> deleteSubcategory(int subcategoryId) async {
    if (subcategoryId == DefaultCategoryIds.unclassifiedExpenseSubcategory ||
        subcategoryId == DefaultCategoryIds.unclassifiedIncomeSubcategory) {
      throw ArgumentError('「未分類」小カテゴリは削除できません。');
    }

    final db = await _db;
    return db.delete(
      DatabaseConstants.tableSubcategories,
      where: '${DatabaseConstants.colId} = ?',
      whereArgs: [subcategoryId],
    );
  }

  // ===========================================================================
  // 金額データ (transactions)
  // ===========================================================================

  /// 金額データを新規登録し、採番された ID を返す。
  /// [BudgetTransaction.subcategoryId] は null のまま登録することも可能。
  Future<int> insertTransaction(BudgetTransaction transaction) async {
    final db = await _db;
    return db.insert(DatabaseConstants.tableTransactions, transaction.toMap());
  }

  /// 指定期間([startDate] 〜 [endDate]、両端含む)の金額データを新しい日付順で取得する。
  Future<List<BudgetTransaction>> getTransactionsByDateRange({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final db = await _db;
    final rows = await db.query(
      DatabaseConstants.tableTransactions,
      where: '${DatabaseConstants.colTransactionDate} BETWEEN ? AND ?',
      whereArgs: [_formatDateOnly(startDate), _formatDateOnly(endDate)],
      orderBy:
          '${DatabaseConstants.colTransactionDate} DESC, ${DatabaseConstants.colId} DESC',
    );
    return rows.map(BudgetTransaction.fromMap).toList();
  }

  /// 金額データを更新し、更新された行数を返す。
  Future<int> updateTransaction(BudgetTransaction transaction) async {
    final id = transaction.id;
    if (id == null) {
      throw ArgumentError('更新対象の BudgetTransaction に id が設定されていません。');
    }
    final db = await _db;
    return db.update(
      DatabaseConstants.tableTransactions,
      transaction.toMap(),
      where: '${DatabaseConstants.colId} = ?',
      whereArgs: [id],
    );
  }

  /// 金額データを削除し、削除された行数を返す。
  Future<int> deleteTransaction(int transactionId) async {
    final db = await _db;
    return db.delete(
      DatabaseConstants.tableTransactions,
      where: '${DatabaseConstants.colId} = ?',
      whereArgs: [transactionId],
    );
  }

  // ===========================================================================
  // 固定収支 (fixed_transactions)
  // ===========================================================================

  /// 固定収支一覧を取得する。
  Future<List<FixedTransaction>> getFixedTransactions() async {
    final db = await _db;
    final rows = await db.query(
      DatabaseConstants.tableFixedTransactions,
      orderBy:
          '${DatabaseConstants.colExecutionDay} ASC, ${DatabaseConstants.colId} ASC',
    );
    return rows.map(FixedTransaction.fromMap).toList();
  }

  /// 固定収支を新規登録し、採番された ID を返す。
  Future<int> insertFixedTransaction(FixedTransaction fixedTransaction) async {
    final db = await _db;
    return db.insert(
      DatabaseConstants.tableFixedTransactions,
      fixedTransaction.toMap(),
    );
  }

  /// 固定収支を更新し、更新された行数を返す(最終生成日の更新などにも使用)。
  Future<int> updateFixedTransaction(FixedTransaction fixedTransaction) async {
    final id = fixedTransaction.id;
    if (id == null) {
      throw ArgumentError('更新対象の FixedTransaction に id が設定されていません。');
    }
    final db = await _db;
    return db.update(
      DatabaseConstants.tableFixedTransactions,
      fixedTransaction.toMap(),
      where: '${DatabaseConstants.colId} = ?',
      whereArgs: [id],
    );
  }

  /// 固定収支を削除する。
  Future<int> deleteFixedTransaction(int fixedTransactionId) async {
    final db = await _db;
    return db.delete(
      DatabaseConstants.tableFixedTransactions,
      where: '${DatabaseConstants.colId} = ?',
      whereArgs: [fixedTransactionId],
    );
  }

  // ===========================================================================
  // 設定 (app_settings)
  // ===========================================================================

  /// 指定キーの設定を取得する。存在しない場合は null。
  Future<AppSetting?> getSetting(String key) async {
    final db = await _db;
    final rows = await db.query(
      DatabaseConstants.tableAppSettings,
      where: '${DatabaseConstants.colKey} = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    return AppSetting.fromMap(rows.first);
  }

  /// 設定値を保存する(既存キーがある場合は上書きする UPSERT 動作)。
  Future<void> upsertSetting({
    required String key,
    required String value,
  }) async {
    final db = await _db;
    final setting = AppSetting(key: key, value: value);
    await db.insert(
      DatabaseConstants.tableAppSettings,
      setting.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// 初期金額(残高の開始値)を整数として取得する。
  Future<int> getInitialBalance() async {
    final setting = await getSetting(AppSettingKeys.initialBalance);
    return int.tryParse(setting?.value ?? '') ?? 0;
  }

  /// 初期金額(残高の開始値)を更新する。
  Future<void> setInitialBalance(int balance) async {
    await upsertSetting(
      key: AppSettingKeys.initialBalance,
      value: balance.toString(),
    );
  }

  static String _formatDateOnly(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }
}
