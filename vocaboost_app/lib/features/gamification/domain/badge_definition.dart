/// Model định nghĩa huy hiệu — collection Firestore `badges_master/{id}`.
///
/// Domain thuần Dart: không import Firebase/Flutter.
class BadgeDefinition {
  const BadgeDefinition({
    required this.id,
    required this.nameVi,
    required this.icon,
    required this.description,
    required this.conditionType,
    required this.conditionValue,
  });

  /// Slug của huy hiệu, đồng thời là id tài liệu (vd: `streak_7`).
  final String id;

  final String nameVi;
  final String icon;
  final String description;

  /// Loại điều kiện (vd: `words_learned`, `streak`, `pronunciation`, `topic_done`).
  final String conditionType;

  /// Ngưỡng điều kiện.
  final int conditionValue;

  factory BadgeDefinition.fromMap(Map<String, dynamic> map) {
    return BadgeDefinition(
      id: _require<String>(map, 'id'),
      nameVi: _require<String>(map, 'nameVi'),
      icon: _require<String>(map, 'icon'),
      description: _require<String>(map, 'description'),
      conditionType: _require<String>(map, 'conditionType'),
      conditionValue: _require<int>(map, 'conditionValue'),
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'nameVi': nameVi,
      'icon': icon,
      'description': description,
      'conditionType': conditionType,
      'conditionValue': conditionValue,
    };
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is BadgeDefinition &&
            id == other.id &&
            nameVi == other.nameVi &&
            icon == other.icon &&
            description == other.description &&
            conditionType == other.conditionType &&
            conditionValue == other.conditionValue;
  }

  @override
  int get hashCode => Object.hash(
        id,
        nameVi,
        icon,
        description,
        conditionType,
        conditionValue,
      );

  @override
  String toString() => 'BadgeDefinition(id: $id, nameVi: $nameVi)';
}

T _require<T>(Map<String, dynamic> map, String key) {
  final value = map[key];
  if (value == null) {
    throw FormatException('Thiếu field bắt buộc "$key".');
  }
  return value as T;
}
