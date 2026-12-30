import '../database/database_constants.dart';

/// 1件ごとの金額(収支)データを表すモデル。
/// sqflite パッケージに同名の `Transaction` クラスが存在するため、
/// 名前衝突を避ける目的で `BudgetTransaction` としている。
///
/// 大カテゴリ(支出・収入)は紐づく中カテゴリ(`categories.transaction_type_id`)から判別する。
class BudgetTransaction {
  const BudgetTransaction({
    this.id,
    required this.amount,
    required this.transactionDate,
    required this.categoryId,
    this.subcategoryId,
    this.memo,
  });

  final int? id;

  /// 金額(円単位の非負整数。浮動小数点誤差を避けるため int で扱う)
  final int amount;

  /// 登録日(年月日のみを使用)
  final DateTime transactionDate;

  /// 中カテゴリID(必須・外部キー)
  final int categoryId;

  /// 小カテゴリID(任意・未選択の場合は null)
  final int? subcategoryId;

  /// 任意のメモ
  final String? memo;

  factory BudgetTransaction.fromMap(Map<String, Object?> map) {
    return BudgetTransaction(
      id: map[DatabaseConstants.colId] as int?,
      amount: map[DatabaseConstants.colAmount] as int,
      transactionDate: _parseDateOnly(
        map[DatabaseConstants.colTransactionDate] as String,
      ),
      categoryId: map[DatabaseConstants.colCategoryId] as int,
      subcategoryId: map[DatabaseConstants.colSubcategoryId] as int?,
      memo: map[DatabaseConstants.colMemo] as String?,
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) DatabaseConstants.colId: id,
      DatabaseConstants.colAmount: amount,
      // 日付範囲検索(BETWEEN 等)やソートを文字列比較で正確に行うため YYYY-MM-DD で保存する
      DatabaseConstants.colTransactionDate: _formatDateOnly(transactionDate),
      DatabaseConstants.colCategoryId: categoryId,
      DatabaseConstants.colSubcategoryId: subcategoryId,
      DatabaseConstants.colMemo: memo,
    };
  }

  BudgetTransaction copyWith({
    int? id,
    int? amount,
    DateTime? transactionDate,
    int? categoryId,
    int? subcategoryId,
    bool clearSubcategoryId = false,
    String? memo,
    bool clearMemo = false,
  }) {
    return BudgetTransaction(
      id: id ?? this.id,
      amount: amount ?? this.amount,
      transactionDate: transactionDate ?? this.transactionDate,
      categoryId: categoryId ?? this.categoryId,
      // null を明示的にセットしたいケースに対応するため専用フラグを用意している
      subcategoryId:
          clearSubcategoryId ? null : (subcategoryId ?? this.subcategoryId),
      memo: clearMemo ? null : (memo ?? this.memo),
    );
  }

  /// DateTime を 'YYYY-MM-DD' 形式の文字列にフォーマットする。
  static String _formatDateOnly(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  /// 'YYYY-MM-DD' 形式の文字列をローカル時刻の DateTime(00:00:00)へ復元する。
  static DateTime _parseDateOnly(String value) {
    final parts = value.split('-');
    return DateTime(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
    );
  }
}
