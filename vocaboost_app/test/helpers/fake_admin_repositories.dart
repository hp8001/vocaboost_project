import 'dart:async';

import 'package:vocaboost_app/features/admin/domain/admin_stats_repository.dart';
import 'package:vocaboost_app/features/admin/domain/admin_topic_repository.dart';
import 'package:vocaboost_app/features/admin/domain/admin_user_repository.dart';
import 'package:vocaboost_app/features/admin/domain/admin_user_summary.dart';
import 'package:vocaboost_app/features/admin/domain/admin_vocab_repository.dart';
import 'package:vocaboost_app/features/admin/domain/apply_total_words_delta.dart';
import 'package:vocaboost_app/features/vocabulary/domain/topic.dart';
import 'package:vocaboost_app/features/vocabulary/domain/vocabulary.dart';

/// Mốc thời gian cố định cho test admin: 2026-11-28 02:00Z (= 09:00 VN).
final defaultAdminNow = DateTime.utc(2026, 11, 28, 2, 0, 0);

class FakeAdminUserRepository implements AdminUserRepository {
  FakeAdminUserRepository({List<AdminUserSummary>? users})
      : users = users ?? [];

  List<AdminUserSummary> users;

  int fetchCalls = 0;
  Object? errorToThrow;
  Completer<void>? fetchGate;

  int setDisabledCalls = 0;
  final List<(String, bool)> setDisabledLog = [];
  Object? setDisabledErrorToThrow;
  Completer<void>? setDisabledGate;

  @override
  Future<List<AdminUserSummary>> fetchUsers() async {
    fetchCalls++;
    if (fetchGate != null) await fetchGate!.future;
    if (errorToThrow != null) throw errorToThrow!;
    return List.of(users);
  }

  @override
  Future<void> setDisabled({required String uid, required bool disabled}) async {
    setDisabledCalls++;
    setDisabledLog.add((uid, disabled));
    if (setDisabledGate != null) await setDisabledGate!.future;
    if (setDisabledErrorToThrow != null) throw setDisabledErrorToThrow!;
    final i = users.indexWhere((u) => u.uid == uid);
    if (i >= 0) users[i] = users[i].copyWith(isDisabled: disabled);
  }
}

class FakeAdminStatsRepository implements AdminStatsRepository {
  FakeAdminStatsRepository({
    this.overview = const AdminOverview(totalUsers: 0, totalVocabularies: 0, activeToday: 0),
  });

  AdminOverview overview;
  int fetchCalls = 0;
  Object? errorToThrow;
  Completer<void>? overviewGate;
  DateTime? lastNow;

  @override
  Future<AdminOverview> fetchOverview({required DateTime now}) async {
    fetchCalls++;
    lastNow = now;
    if (overviewGate != null) await overviewGate!.future;
    if (errorToThrow != null) throw errorToThrow!;
    return overview;
  }
}

class FakeAdminTopicRepository implements AdminTopicRepository {
  FakeAdminTopicRepository({List<Topic>? topics}) : topics = topics ?? [];

  List<Topic> topics;

  int fetchCalls = 0;
  Object? errorToThrow;
  Completer<void>? fetchGate;

  int createCalls = 0;
  final List<Topic> createLog = [];
  Object? createErrorToThrow;
  Completer<void>? createGate;

  int updateCalls = 0;
  final List<Topic> updateLog = [];
  Object? updateErrorToThrow;
  Completer<void>? updateGate;

  int setActiveCalls = 0;
  final List<(String, bool)> setActiveLog = [];
  Object? setActiveErrorToThrow;
  Completer<void>? setActiveGate;

  @override
  Future<List<Topic>> fetchTopics() async {
    fetchCalls++;
    if (fetchGate != null) await fetchGate!.future;
    if (errorToThrow != null) throw errorToThrow!;
    final sorted = [...topics]..sort((a, b) => a.order.compareTo(b.order));
    return sorted;
  }

  @override
  Future<Topic?> fetchTopicById(String topicId) async {
    for (final t in topics) {
      if (t.id == topicId) return t;
    }
    return null;
  }

  @override
  Future<void> createTopic(Topic topic) async {
    createCalls++;
    createLog.add(topic);
    if (createGate != null) await createGate!.future;
    if (createErrorToThrow != null) throw createErrorToThrow!;
    final exists = topics.any((t) => t.id == topic.id);
    if (exists) throw TopicSlugExistsException(topic.id);
    topics.add(topic);
  }

  @override
  Future<void> updateTopic(Topic topic) async {
    updateCalls++;
    updateLog.add(topic);
    if (updateGate != null) await updateGate!.future;
    if (updateErrorToThrow != null) throw updateErrorToThrow!;
    final i = topics.indexWhere((t) => t.id == topic.id);
    if (i >= 0) topics[i] = topic;
  }

  @override
  Future<void> setActive({required String topicId, required bool active}) async {
    setActiveCalls++;
    setActiveLog.add((topicId, active));
    if (setActiveGate != null) await setActiveGate!.future;
    if (setActiveErrorToThrow != null) throw setActiveErrorToThrow!;
    final i = topics.indexWhere((t) => t.id == topicId);
    if (i >= 0) {
      topics[i] = Topic(
        id: topics[i].id,
        nameVi: topics[i].nameVi,
        nameEn: topics[i].nameEn,
        icon: topics[i].icon,
        totalWords: topics[i].totalWords,
        order: topics[i].order,
        isActive: active,
      );
    }
  }
}

class FakeAdminVocabRepository implements AdminVocabRepository {
  FakeAdminVocabRepository({
    List<Vocabulary>? vocabularies,
    List<Topic>? topics,
  })  : vocabularies = vocabularies ?? [],
        topics = topics ?? [];

  List<Vocabulary> vocabularies;
  List<Topic> topics;

  int fetchByTopicCalls = 0;
  Object? errorToThrow;
  Completer<void>? fetchGate;

  int createCalls = 0;
  final List<Vocabulary> createLog = [];
  Object? createErrorToThrow;
  Completer<void>? createGate;

  int updateCalls = 0;
  final List<Vocabulary> updateLog = [];
  Object? updateErrorToThrow;
  Completer<void>? updateGate;

  int setActiveCalls = 0;
  final List<(String, bool)> setActiveLog = [];
  Object? setActiveErrorToThrow;
  Completer<void>? setActiveGate;

  int deleteCalls = 0;
  final List<String> deleteLog = [];
  Object? deleteErrorToThrow;
  Completer<void>? deleteGate;

  @override
  Future<List<Vocabulary>> fetchByTopic(String topicId) async {
    fetchByTopicCalls++;
    if (fetchGate != null) await fetchGate!.future;
    if (errorToThrow != null) throw errorToThrow!;
    return vocabularies.where((v) => v.topicId == topicId).toList();
  }

  @override
  Future<Vocabulary?> fetchById(String wordId) async {
    for (final v in vocabularies) {
      if (v.id == wordId) return v;
    }
    return null;
  }

  @override
  Future<void> createVocabulary({
    required String word,
    required String meaning,
    required String ipa,
    required String exampleEn,
    required String exampleVi,
    required String topicId,
    required String partOfSpeech,
    required String cefrLevel,
    required bool isActive,
  }) async {
    createCalls++;
    if (createGate != null) await createGate!.future;
    if (createErrorToThrow != null) throw createErrorToThrow!;
    if (!topics.any((t) => t.id == topicId)) throw TopicNotFoundException(topicId);
    final id = 'w-create-$createCalls';
    final v = Vocabulary(
      id: id,
      word: word,
      meaning: meaning,
      ipa: ipa,
      exampleEn: exampleEn,
      exampleVi: exampleVi,
      topicId: topicId,
      partOfSpeech: partOfSpeech,
      cefrLevel: cefrLevel,
      isActive: isActive,
    );
    vocabularies.add(v);
    createLog.add(v);
    _syncTopicWords(topicId, isActive ? 1 : 0);
  }

  @override
  Future<void> updateVocabulary(Vocabulary vocabulary) async {
    updateCalls++;
    updateLog.add(vocabulary);
    if (updateGate != null) await updateGate!.future;
    if (updateErrorToThrow != null) throw updateErrorToThrow!;
    final i = vocabularies.indexWhere((v) => v.id == vocabulary.id);
    if (i < 0) throw VocabularyNotFoundException(vocabulary.id);
    final old = vocabularies[i];
    final delta = totalWordsDelta(
      wasActive: old.isActive,
      willBeActive: vocabulary.isActive,
    );
    if (delta != 0 && !topics.any((t) => t.id == vocabulary.topicId)) {
      throw TopicNotFoundException(vocabulary.topicId);
    }
    vocabularies[i] = vocabulary;
    if (delta != 0) _syncTopicWords(vocabulary.topicId, delta);
  }

  @override
  Future<void> setActive({required String wordId, required bool active}) async {
    setActiveCalls++;
    setActiveLog.add((wordId, active));
    if (setActiveGate != null) await setActiveGate!.future;
    if (setActiveErrorToThrow != null) throw setActiveErrorToThrow!;
    final i = vocabularies.indexWhere((v) => v.id == wordId);
    if (i < 0) throw VocabularyNotFoundException(wordId);
    final old = vocabularies[i];
    final delta = totalWordsDelta(wasActive: old.isActive, willBeActive: active);
    if (delta != 0 && !topics.any((t) => t.id == old.topicId)) {
      throw TopicNotFoundException(old.topicId);
    }
    vocabularies[i] = _withActive(old, active);
    if (delta != 0) _syncTopicWords(old.topicId, delta);
  }

  @override
  Future<void> deleteVocabulary(String wordId) async {
    deleteCalls++;
    deleteLog.add(wordId);
    if (deleteGate != null) await deleteGate!.future;
    if (deleteErrorToThrow != null) throw deleteErrorToThrow!;
    final i = vocabularies.indexWhere((v) => v.id == wordId);
    if (i < 0) throw VocabularyNotFoundException(wordId);
    final old = vocabularies.removeAt(i);
    if (old.isActive) _syncTopicWords(old.topicId, -1); // chủ đề mất → bỏ qua
  }

  void _syncTopicWords(String topicId, int delta) {
    final idx = topics.indexWhere((t) => t.id == topicId);
    if (idx < 0) return;
    final t = topics[idx];
    topics[idx] = Topic(
      id: t.id,
      nameVi: t.nameVi,
      nameEn: t.nameEn,
      icon: t.icon,
      totalWords: applyTotalWordsDelta(t.totalWords, delta),
      order: t.order,
      isActive: t.isActive,
    );
  }

  static Vocabulary _withActive(Vocabulary v, bool active) => Vocabulary(
        id: v.id,
        word: v.word,
        meaning: v.meaning,
        ipa: v.ipa,
        exampleEn: v.exampleEn,
        exampleVi: v.exampleVi,
        topicId: v.topicId,
        partOfSpeech: v.partOfSpeech,
        cefrLevel: v.cefrLevel,
        isActive: active,
      );
}
