import '../database/database_constants.dart';

/// 小カテゴリを表すモデル(例: 未分類、外食、ボーナスなど)。
/// 必ず1つの中カテゴリ([categoryId])に属する。
class Subcategory {
  const Subcategory({
    this.id,
    required this.name,
    required this.categoryId,
    this.iconName = defaultIconName,
    this.sortOrder,
  });

  static const String defaultIconName = 'menu';

  final int? id;
  final String name;

  /// 親となる中カテゴリのID(外部キー)
  final int categoryId;

  /// アイコン識別子(例: 'menu', 'restaurant')
  final String iconName;

  /// 画面上の並び順(小さいほど先頭。「未分類」など順序固定外は null)
  final int? sortOrder;

  factory Subcategory.fromMap(Map<String, Object?> map) {
    return Subcategory(
      id: map[DatabaseConstants.colId] as int?,
      name: map[DatabaseConstants.colName] as String,
      categoryId: map[DatabaseConstants.colCategoryId] as int,
      iconName: map[DatabaseConstants.colIconName] as String,
      sortOrder: map[DatabaseConstants.colSortOrder] as int?,
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) DatabaseConstants.colId: id,
      DatabaseConstants.colName: name,
      DatabaseConstants.colCategoryId: categoryId,
      DatabaseConstants.colIconName: iconName,
      DatabaseConstants.colSortOrder: sortOrder,
    };
  }

  Subcategory copyWith({
    int? id,
    String? name,
    int? categoryId,
    String? iconName,
    int? sortOrder,
    bool clearSortOrder = false,
  }) {
    return Subcategory(
      id: id ?? this.id,
      name: name ?? this.name,
      categoryId: categoryId ?? this.categoryId,
      iconName: iconName ?? this.iconName,
      sortOrder: clearSortOrder ? null : (sortOrder ?? this.sortOrder),
    );
  }
}
