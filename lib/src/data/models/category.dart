import '../database/database_constants.dart';
import 'transaction_type.dart';

/// 中カテゴリを表すモデル(例: 未分類、食費、給料など)。
/// 大カテゴリ(支出・収入)に紐づく。
class Category {
  const Category({
    this.id,
    required this.name,
    required this.transactionType,
    this.iconName = defaultIconName,
    this.color = defaultColor,
    this.sortOrder,
  });

  static const String defaultIconName = 'menu';
  static const String defaultColor = '#303030';

  final int? id;
  final String name;
  final TransactionType transactionType;

  /// アイコン識別子(例: 'menu', 'local_dining')
  final String iconName;

  /// グラフや一覧表示で使用する色コード(例: '#303030', '#FFFF00')
  final String color;

  /// 画面上の並び順(小さいほど先頭。「未分類」など順序固定外は null)
  final int? sortOrder;

  factory Category.fromMap(Map<String, Object?> map) {
    return Category(
      id: map[DatabaseConstants.colId] as int?,
      name: map[DatabaseConstants.colName] as String,
      transactionType: TransactionType.fromId(
        map[DatabaseConstants.colTransactionTypeId] as int,
      ),
      iconName: map[DatabaseConstants.colIconName] as String,
      color: map[DatabaseConstants.colColor] as String,
      sortOrder: map[DatabaseConstants.colSortOrder] as int?,
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) DatabaseConstants.colId: id,
      DatabaseConstants.colName: name,
      DatabaseConstants.colTransactionTypeId: transactionType.id,
      DatabaseConstants.colIconName: iconName,
      DatabaseConstants.colColor: color,
      DatabaseConstants.colSortOrder: sortOrder,
    };
  }

  Category copyWith({
    int? id,
    String? name,
    TransactionType? transactionType,
    String? iconName,
    String? color,
    int? sortOrder,
    bool clearSortOrder = false,
  }) {
    return Category(
      id: id ?? this.id,
      name: name ?? this.name,
      transactionType: transactionType ?? this.transactionType,
      iconName: iconName ?? this.iconName,
      color: color ?? this.color,
      sortOrder: clearSortOrder ? null : (sortOrder ?? this.sortOrder),
    );
  }
}
