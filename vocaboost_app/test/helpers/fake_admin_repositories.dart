import 'dart:async';

import 'package:vocaboost_app/features/admin/domain/admin_stats_repository.dart';
import 'package:vocaboost_app/features/admin/domain/admin_topic_repository.dart';
import 'package:vocaboost_app/features/admin/domain/admin_user_repository.dart';
import 'package:vocaboost_app/features/admin/domain/admin_user_summary.dart';
import 'package:vocaboost_app/features/vocabulary/domain/topic.dart';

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
