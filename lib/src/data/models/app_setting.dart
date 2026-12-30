import '../database/database_constants.dart';

/// アプリ全体の設定値(初期金額、集計開始日など)を Key-Value 形式で保持するモデル。
/// すべての設定をSQLite内に格納しておくことで、DBファイルのエクスポート時に設定も含めて引き継げる。
class AppSetting {
  const AppSetting({
    required this.key,
    required this.value,
  });

  final String key;
  final String value;

  factory AppSetting.fromMap(Map<String, Object?> map) {
    return AppSetting(
      key: map[DatabaseConstants.colKey] as String,
      value: map[DatabaseConstants.colValue] as String,
    );
  }

  Map<String, Object?> toMap() {
    return {
      DatabaseConstants.colKey: key,
      DatabaseConstants.colValue: value,
    };
  }
}
