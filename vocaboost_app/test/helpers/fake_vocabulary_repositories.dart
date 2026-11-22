import 'package:vocaboost_app/features/vocabulary/domain/topic.dart';
import 'package:vocaboost_app/features/vocabulary/domain/topic_repository.dart';
import 'package:vocaboost_app/features/vocabulary/domain/vocabulary.dart';
import 'package:vocaboost_app/features/vocabulary/domain/vocabulary_repository.dart';

/// Fake [TopicRepository] đếm số lần gọi, cho phép cấu hình lỗi/dữ liệu.
class FakeTopicRepository implements TopicRepository {
  FakeTopicRepository({this.topics = const [], this.errorToThrow});

  List<Topic> topics;
  Object? errorToThrow;

  int fetchActiveTopicsCalls = 0;
  int fetchTopicByIdCalls = 0;
  int prefetchActiveTopicsCalls = 0;

  @override
  Future<List<Topic>> fetchActiveTopics() async {
    fetchActiveTopicsCalls++;
    final e = errorToThrow;
    if (e != null) throw e;
    return topics;
  }

  @override
  Future<Topic?> fetchTopicById(String id) async {
    fetchTopicByIdCalls++;
    final e = errorToThrow;
    if (e != null) throw e;
    for (final topic in topics) {
      if (topic.id == id) return topic;
    }
    return null;
  }

  @override
  Future<void> prefetchActiveTopics() async {
    prefetchActiveTopicsCalls++;
    final e = errorToThrow;
    if (e != null) throw e;
  }
}

/// Fake [VocabularyRepository] đếm số lần gọi, cho phép cấu hình lỗi/dữ liệu.
class FakeVocabularyRepository implements VocabularyRepository {
  FakeVocabularyRepository({this.vocabularies = const [], this.errorToThrow});

  List<Vocabulary> vocabularies;
  Object? errorToThrow;

  int fetchActiveByTopicCalls = 0;
  int fetchVocabularyByIdCalls = 0;
  int fetchAllActiveCalls = 0;
  int prefetchActiveVocabulariesCalls = 0;

  @override
  Future<List<Vocabulary>> fetchActiveByTopic(String topicId) async {
    fetchActiveByTopicCalls++;
    final e = errorToThrow;
    if (e != null) throw e;
    return vocabularies
        .where((v) => v.topicId == topicId && v.isActive)
        .toList();
  }

  @override
  Future<Vocabulary?> fetchVocabularyById(String id) async {
    fetchVocabularyByIdCalls++;
    final e = errorToThrow;
    if (e != null) throw e;
    for (final v in vocabularies) {
      if (v.id == id) return v;
    }
    return null;
  }

  @override
  Future<List<Vocabulary>> fetchAllActive() async {
    fetchAllActiveCalls++;
    final e = errorToThrow;
    if (e != null) throw e;
    return vocabularies.where((v) => v.isActive).toList();
  }

  @override
  Future<void> prefetchActiveVocabularies() async {
    prefetchActiveVocabulariesCalls++;
    final e = errorToThrow;
    if (e != null) throw e;
  }
}

/// Mẫu [Topic] cho test.
Topic makeTopic({
  String id = 'family',
  String nameVi = 'Gia đình',
  int totalWords = 2,
  int order = 1,
  bool isActive = true,
}) =>
    Topic(
      id: id,
      nameVi: nameVi,
      nameEn: 'Family',
      icon: '👨‍👩‍👧‍👦',
      totalWords: totalWords,
      order: order,
      isActive: isActive,
    );

/// Mẫu [Vocabulary] cho test.
Vocabulary makeVocabulary({
  String id = 'w1',
  String word = 'mother',
  String topicId = 'family',
  bool isActive = true,
}) =>
    Vocabulary(
      id: id,
      word: word,
      meaning: 'mẹ',
      ipa: '/ˈmʌðər/',
      exampleEn: 'My mother cooks dinner.',
      exampleVi: 'Mẹ tôi nấu bữa tối.',
      topicId: topicId,
      partOfSpeech: 'n',
      cefrLevel: 'A1',
      isActive: isActive,
    );
