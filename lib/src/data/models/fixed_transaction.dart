import '../database/database_constants.dart';

/// 固定収支の繰り返し周期を表す列挙型。
enum FixedTransactionCycle {
  monthly('monthly'),
  yearly('yearly');

  const FixedTransactionCycle(this.value);

  /// データベースに保存する文字列表現
  final String value;

  static FixedTransactionCycle fromValue(String value) {
    return FixedTransactionCycle.values.firstWhere(
      (cycle) => cycle.value == value,
      orElse: () => throw ArgumentError('未定義の周期です: $value'),
    );
  }
}

/// 毎月・毎年など定期的に発生する固定収支を表すモデル。
class FixedTransaction {
  const FixedTransaction({
    this.id,
    required this.amount,
    required this.categoryId,
    this.subcategoryId,
    this.memo,
    required this.cycle,
    required this.startDate,
    this.endDate,
    required this.executionDay,
    this.executionMonth,
    this.lastGeneratedDate,
  });

  final int? id;

  /// 金額(円単位の非負整数)
  final int amount;

  /// 中カテゴリID(必須・外部キー)
  final int categoryId;

  /// 小カテゴリID(任意・未選択の場合は null)
  final int? subcategoryId;

  /// 任意のメモ(例: '音楽サブスク', 'おこづかい')
  final String? memo;

  /// 繰り返し周期(例: monthly, yearly)
  final FixedTransactionCycle cycle;

  /// 適用開始日
  final DateTime startDate;

  /// 適用終了日(無期限の場合は null)
  final DateTime? endDate;

  /// 実行日(1〜31。小の月など存在しない日の扱いは自動生成ロジック側で月末に丸める想定)
  final int executionDay;

  /// 実行月(1〜12。monthly の場合は null、yearly の場合に指定する)
  final int? executionMonth;

  /// 最後に金額テーブルへ自動生成した日付(未生成の場合は null)
  final DateTime? lastGeneratedDate;

  factory FixedTransaction.fromMap(Map<String, Object?> map) {
    final endDateStr = map[DatabaseConstants.colEndDate] as String?;
    final lastGeneratedDateStr =
        map[DatabaseConstants.colLastGeneratedDate] as String?;

    return FixedTransaction(
      id: map[DatabaseConstants.colId] as int?,
      amount: map[DatabaseConstants.colAmount] as int,
      categoryId: map[DatabaseConstants.colCategoryId] as int,
      subcategoryId: map[DatabaseConstants.colSubcategoryId] as int?,
      memo: map[DatabaseConstants.colMemo] as String?,
      cycle: FixedTransactionCycle.fromValue(
        map[DatabaseConstants.colCycle] as String,
      ),
      startDate: _parseDateOnly(map[DatabaseConstants.colStartDate] as String),
      endDate: endDateStr != null ? _parseDateOnly(endDateStr) : null,
      executionDay: map[DatabaseConstants.colExecutionDay] as int,
      executionMonth: map[DatabaseConstants.colExecutionMonth] as int?,
      lastGeneratedDate: lastGeneratedDateStr != null
          ? _parseDateOnly(lastGeneratedDateStr)
          : null,
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) DatabaseConstants.colId: id,
      DatabaseConstants.colAmount: amount,
      DatabaseConstants.colCategoryId: categoryId,
      DatabaseConstants.colSubcategoryId: subcategoryId,
      DatabaseConstants.colMemo: memo,
      DatabaseConstants.colCycle: cycle.value,
      DatabaseConstants.colStartDate: _formatDateOnly(startDate),
      DatabaseConstants.colEndDate:
          endDate != null ? _formatDateOnly(endDate!) : null,
      DatabaseConstants.colExecutionDay: executionDay,
      DatabaseConstants.colExecutionMonth: executionMonth,
      DatabaseConstants.colLastGeneratedDate: lastGeneratedDate != null
          ? _formatDateOnly(lastGeneratedDate!)
          : null,
    };
  }

  FixedTransaction copyWith({
    int? id,
    int? amount,
    int? categoryId,
    int? subcategoryId,
    bool clearSubcategoryId = false,
    String? memo,
    bool clearMemo = false,
    FixedTransactionCycle? cycle,
    DateTime? startDate,
    DateTime? endDate,
    bool clearEndDate = false,
    int? executionDay,
    int? executionMonth,
    bool clearExecutionMonth = false,
    DateTime? lastGeneratedDate,
    bool clearLastGeneratedDate = false,
  }) {
    return FixedTransaction(
      id: id ?? this.id,
      amount: amount ?? this.amount,
      categoryId: categoryId ?? this.categoryId,
      subcategoryId:
          clearSubcategoryId ? null : (subcategoryId ?? this.subcategoryId),
      memo: clearMemo ? null : (memo ?? this.memo),
      cycle: cycle ?? this.cycle,
      startDate: startDate ?? this.startDate,
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      executionDay: executionDay ?? this.executionDay,
      executionMonth:
          clearExecutionMonth ? null : (executionMonth ?? this.executionMonth),
      lastGeneratedDate: clearLastGeneratedDate
          ? null
          : (lastGeneratedDate ?? this.lastGeneratedDate),
    );
  }

  static String _formatDateOnly(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  static DateTime _parseDateOnly(String value) {
    final parts = value.split('-');
    return DateTime(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
    );
  }
}
