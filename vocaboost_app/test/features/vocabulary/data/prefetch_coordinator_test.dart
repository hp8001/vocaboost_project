import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vocaboost_app/core/constants/offline_constants.dart';
import 'package:vocaboost_app/features/vocabulary/data/prefetch_coordinator.dart';

import '../../../helpers/fake_vocabulary_repositories.dart';

void main() {
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  PrefetchCoordinator buildCoordinator({
    required DateTime Function() now,
    FakeTopicRepository? topics,
    FakeVocabularyRepository? vocab,
  }) {
    return PrefetchCoordinator(
      prefs: prefs,
      now: now,
      topicRepository: topics ?? FakeTopicRepository(),
      vocabularyRepository: vocab ?? FakeVocabularyRepository(),
    );
  }

  group('PrefetchCoordinator', () {
    test('lần đầu (chưa có mốc) gọi cả 2 repository và ghi mốc UTC', () async {
      final fakeTopics = FakeTopicRepository();
      final fakeVocab = FakeVocabularyRepository();
      final now = DateTime.utc(2026, 11, 19, 10);

      final coordinator = buildCoordinator(
        now: () => now,
        topics: fakeTopics,
        vocab: fakeVocab,
      );
      await coordinator.runIfDue();

      expect(fakeTopics.prefetchActiveTopicsCalls, 1);
      expect(fakeVocab.prefetchActiveVocabulariesCalls, 1);
      expect(
        prefs.getString(OfflineConstants.prefetchLastRunKey),
        now.toIso8601String(),
      );
    });

    test('gọi lại trong 24h → không gọi thêm', () async {
      final fakeTopics = FakeTopicRepository();
      final fakeVocab = FakeVocabularyRepository();
      final t0 = DateTime.utc(2026, 11, 19, 10);
      var now = t0;

      final coordinator = buildCoordinator(
        now: () => now,
        topics: fakeTopics,
        vocab: fakeVocab,
      );
      await coordinator.runIfDue();
      expect(fakeTopics.prefetchActiveTopicsCalls, 1);

      now = t0.add(const Duration(hours: 1));
      await coordinator.runIfDue();
      expect(fakeTopics.prefetchActiveTopicsCalls, 1);
      expect(fakeVocab.prefetchActiveVocabulariesCalls, 1);
    });

    test('sau 24h → gọi lại và cập nhật mốc', () async {
      final fakeTopics = FakeTopicRepository();
      final fakeVocab = FakeVocabularyRepository();
      final t0 = DateTime.utc(2026, 11, 19, 10);
      var now = t0;

      final coordinator = buildCoordinator(
        now: () => now,
        topics: fakeTopics,
        vocab: fakeVocab,
      );
      await coordinator.runIfDue();
      expect(fakeTopics.prefetchActiveTopicsCalls, 1);

      now = t0.add(const Duration(hours: 25));
      await coordinator.runIfDue();
      expect(fakeTopics.prefetchActiveTopicsCalls, 2);
      expect(fakeVocab.prefetchActiveVocabulariesCalls, 2);
      expect(
        prefs.getString(OfflineConstants.prefetchLastRunKey),
        now.toIso8601String(),
      );
    });

    test('gọi đồng thời → chỉ chạy một lần', () async {
      final fakeTopics = FakeTopicRepository();
      final fakeVocab = FakeVocabularyRepository();
      final coordinator = buildCoordinator(
        now: () => DateTime.utc(2026, 11, 19, 10),
        topics: fakeTopics,
        vocab: fakeVocab,
      );

      final f = coordinator.runIfDue();
      final g = coordinator.runIfDue();
      await Future.wait([f, g]);

      expect(fakeTopics.prefetchActiveTopicsCalls, 1);
      expect(fakeVocab.prefetchActiveVocabulariesCalls, 1);
      expect(prefs.getString(OfflineConstants.prefetchLastRunKey), isNotNull);
    });

    test('thất bại → không ghi mốc 24h; chặn thử lại ngay; sau 10 phút thử lại được',
        () async {
      final fakeTopics = FakeTopicRepository(errorToThrow: Exception('offline'));
      final fakeVocab = FakeVocabularyRepository();
      final t0 = DateTime.utc(2026, 11, 19, 10);
      var now = t0;

      final coordinator = buildCoordinator(
        now: () => now,
        topics: fakeTopics,
        vocab: fakeVocab,
      );
      await coordinator.runIfDue();

      expect(fakeTopics.prefetchActiveTopicsCalls, 1);
      expect(prefs.getString(OfflineConstants.prefetchLastRunKey), isNull);

      // Hết lỗi nhưng gọi lại ngay (trong cooldown 10 phút) → bị chặn.
      fakeTopics.errorToThrow = null;
      await coordinator.runIfDue();
      expect(fakeTopics.prefetchActiveTopicsCalls, 1);

      // Sau 10 phút → thử lại được.
      now = t0.add(const Duration(minutes: 11));
      await coordinator.runIfDue();
      expect(fakeTopics.prefetchActiveTopicsCalls, 2);
      expect(fakeVocab.prefetchActiveVocabulariesCalls, 1);
      expect(
        prefs.getString(OfflineConstants.prefetchLastRunKey),
        now.toIso8601String(),
      );
    });

    test('thất bại ở vocab → không ghi mốc (mốc chỉ ghi khi cả hai thành công)',
        () async {
      final fakeTopics = FakeTopicRepository();
      final fakeVocab = FakeVocabularyRepository(errorToThrow: Exception('offline'));
      final coordinator = buildCoordinator(
        now: () => DateTime.utc(2026, 11, 19, 10),
        topics: fakeTopics,
        vocab: fakeVocab,
      );

      await coordinator.runIfDue();

      expect(prefs.getString(OfflineConstants.prefetchLastRunKey), isNull);
      expect(fakeTopics.prefetchActiveTopicsCalls, 1);
      expect(fakeVocab.prefetchActiveVocabulariesCalls, 1);
    });
  });
}
