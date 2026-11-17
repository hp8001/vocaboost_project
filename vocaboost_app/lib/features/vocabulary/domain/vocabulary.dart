/// Model từ vựng — collection Firestore `vocabularies/{id}`.
///
/// Domain thuần Dart: không import Firebase/Flutter.
class Vocabulary {
  const Vocabulary({
    required this.id,
    required this.word,
    required this.meaning,
    required this.ipa,
    required this.exampleEn,
    required this.exampleVi,
    required this.topicId,
    required this.partOfSpeech,
    required this.cefrLevel,
    required this.isActive,
  });

  final String id;

  /// Từ tiếng Anh.
  final String word;

  /// Nghĩa tiếng Việt.
  final String meaning;

  /// Phiên âm IPA (vd: `/ˈfæmɪli/`).
  final String ipa;

  final String exampleEn;
  final String exampleVi;

  /// FK → `topics.id`.
  final String topicId;

  /// Từ loại: `n` / `v` / `adj` / `adv`.
  final String partOfSpeech;

  /// Trình độ CEFR: `A1` / `A2` / `B1`.
  final String cefrLevel;

  /// Admin có thể ẩn từ khỏi app learner.
  final bool isActive;

  factory Vocabulary.fromMap(Map<String, dynamic> map) {
    return Vocabulary(
      id: _require<String>(map, 'id'),
      word: _require<String>(map, 'word'),
      meaning: _require<String>(map, 'meaning'),
      ipa: _require<String>(map, 'ipa'),
      exampleEn: _require<String>(map, 'exampleEn'),
      exampleVi: _require<String>(map, 'exampleVi'),
      topicId: _require<String>(map, 'topicId'),
      partOfSpeech: _require<String>(map, 'partOfSpeech'),
      cefrLevel: _require<String>(map, 'cefr_level'),
      isActive: _require<bool>(map, 'isActive'),
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'word': word,
      'meaning': meaning,
      'ipa': ipa,
      'exampleEn': exampleEn,
      'exampleVi': exampleVi,
      'topicId': topicId,
      'partOfSpeech': partOfSpeech,
      'cefr_level': cefrLevel,
      'isActive': isActive,
    };
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is Vocabulary &&
            id == other.id &&
            word == other.word &&
            meaning == other.meaning &&
            ipa == other.ipa &&
            exampleEn == other.exampleEn &&
            exampleVi == other.exampleVi &&
            topicId == other.topicId &&
            partOfSpeech == other.partOfSpeech &&
            cefrLevel == other.cefrLevel &&
            isActive == other.isActive;
  }

  @override
  int get hashCode => Object.hash(
        id,
        word,
        meaning,
        ipa,
        exampleEn,
        exampleVi,
        topicId,
        partOfSpeech,
        cefrLevel,
        isActive,
      );

  @override
  String toString() => 'Vocabulary(id: $id, word: $word, topicId: $topicId)';
}

T _require<T>(Map<String, dynamic> map, String key) {
  final value = map[key];
  if (value == null) {
    throw FormatException('Thiếu field bắt buộc "$key".');
  }
  return value as T;
}
