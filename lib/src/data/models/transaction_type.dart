/// 大カテゴリ(支出・収入)を表す列挙型。
/// データベースの `transaction_types` テーブルの主キー(id)と1対1で対応する。
enum TransactionType {
  expense(id: 1, label: '支出'),
  income(id: 2, label: '収入');

  const TransactionType({
    required this.id,
    required this.label,
  });

  /// `transaction_types.id` に対応する固定ID
  final int id;

  /// 画面表示用の日本語ラベル
  final String label;

  /// データベースから取得したIDを [TransactionType] に変換する。
  static TransactionType fromId(int id) {
    return TransactionType.values.firstWhere(
      (type) => type.id == id,
      orElse: () => throw ArgumentError('未定義の transaction_type_id です: $id'),
    );
  }
}
