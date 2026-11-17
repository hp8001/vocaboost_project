/// Model chủ đề từ vựng — collection Firestore `topics/{id}`.
///
/// Domain thuần Dart: không import Firebase/Flutter.
class Topic {
  const Topic({
    required this.id,
    required this.nameVi,
    required this.nameEn,
    required this.icon,
    required this.totalWords,
    required this.order,
    required this.isActive,
  });

  /// Slug của chủ đề, đồng thời là id tài liệu (vd: `family`, `travel`).
  final String id;

  final String nameVi;
  final String nameEn;

  /// Biểu tượng dạng emoji.
  final String icon;

  final int totalWords;

  /// Thứ tự hiển thị.
  final int order;

  /// Admin có thể ẩn chủ đề khỏi app learner.
  final bool isActive;

  factory Topic.fromMap(Map<String, dynamic> map) {
    return Topic(
      id: _require<String>(map, 'id'),
      nameVi: _require<String>(map, 'nameVi'),
      nameEn: _require<String>(map, 'nameEn'),
      icon: _require<String>(map, 'icon'),
      totalWords: _require<int>(map, 'totalWords'),
      order: _require<int>(map, 'order'),
      isActive: _require<bool>(map, 'isActive'),
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'nameVi': nameVi,
      'nameEn': nameEn,
      'icon': icon,
      'totalWords': totalWords,
      'order': order,
      'isActive': isActive,
    };
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is Topic &&
            id == other.id &&
            nameVi == other.nameVi &&
            nameEn == other.nameEn &&
            icon == other.icon &&
            totalWords == other.totalWords &&
            order == other.order &&
            isActive == other.isActive;
  }

  @override
  int get hashCode =>
      Object.hash(id, nameVi, nameEn, icon, totalWords, order, isActive);

  @override
  String toString() => 'Topic(id: $id, nameVi: $nameVi, isActive: $isActive)';
}

T _require<T>(Map<String, dynamic> map, String key) {
  final value = map[key];
  if (value == null) {
    throw FormatException('Thiếu field bắt buộc "$key".');
  }
  return value as T;
}
