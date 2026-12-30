/// データベース全体で使用するテーブル名・カラム名・設定キーなどの定数定義。
/// SQL文やMapのキーを文字列リテラルで直書きするとタイポによるバグが起きやすいため、
/// 定数クラスに集約して管理する。
abstract final class DatabaseConstants {
  static const String databaseName = 'subcategory_household_accounts.db';
  static const int databaseVersion = 1;

  // --- テーブル名(作成・定義順) ---
  static const String tableTransactionTypes = 'transaction_types';
  static const String tableCategories = 'categories';
  static const String tableSubcategories = 'subcategories';
  static const String tableTransactions = 'transactions';
  static const String tableFixedTransactions = 'fixed_transactions';
  static const String tableAppSettings = 'app_settings';

  // --- 共通カラム ---
  static const String colId = 'id';

  // --- 1. 大カテゴリテーブル (transaction_types) ---
  static const String colName = 'name';

  // --- 2. 中カテゴリテーブル (categories) ---
  static const String colTransactionTypeId = 'transaction_type_id';
  static const String colIconName = 'icon_name';
  static const String colColor = 'color';
  static const String colSortOrder = 'sort_order';

  // --- 3. 小カテゴリテーブル (subcategories) ---
  static const String colCategoryId = 'category_id';

  // --- 4. 金額テーブル (transactions) ---
  static const String colAmount = 'amount';
  static const String colTransactionDate = 'transaction_date';
  static const String colSubcategoryId = 'subcategory_id';
  static const String colMemo = 'memo';

  // --- 5. 固定収支テーブル (fixed_transactions) ---
  static const String colCycle = 'cycle';
  static const String colStartDate = 'start_date';
  static const String colEndDate = 'end_date';
  static const String colExecutionDay = 'execution_day';
  static const String colExecutionMonth = 'execution_month';
  static const String colLastGeneratedDate = 'last_generated_date';

  // --- 6. 設定テーブル (app_settings) ---
  static const String colKey = 'key';
  static const String colValue = 'value';
}

/// 初期データとして登録される「未分類」中カテゴリ・小カテゴリの固定ID。
abstract final class DefaultCategoryIds {
  static const int unclassifiedExpenseCategory = 1;
  static const int unclassifiedIncomeCategory = 2;
  static const int unclassifiedExpenseSubcategory = 1;
  static const int unclassifiedIncomeSubcategory = 2;
}

/// app_settings テーブルで使用する設定キーの定数。
abstract final class AppSettingKeys {
  /// 初期金額(残高の開始値・円単位の整数文字列)
  static const String initialBalance = 'initial_balance';

  /// カラーテーマ('system' / 'light' / 'dark' 等)
  static const String colorTheme = 'color_theme';
}
