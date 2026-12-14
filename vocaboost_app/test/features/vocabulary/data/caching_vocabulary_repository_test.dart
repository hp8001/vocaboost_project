import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/vocabulary/data/caching_vocabulary_repository.dart';
import 'package:vocaboost_app/features/vocabulary/domain/offline_data_policy.dart';
import 'package:vocaboost_app/features/vocabulary/domain/vocabulary.dart';

import '../../../helpers/fake_vocabulary_repositories.dart';

/// Fake có cổng: giữ `fetchAllActive` dang dở cho tới khi mở gate.
class _GatedVocabularyRepository extends FakeVocabularyRepository {
  _GatedVocabularyRepository({required super.vocabularies});

  final gate = Completer<void>();

  @override
  Future<List<Vocabulary>> fetchAllActive() async {
    fetchAllActiveCalls++;
    await gate.future;
    return vocabularies.where((v) => v.isActive).toList();
  }
}

void main() {
  group('CachingVocabularyRepository', () {
    late DateTime now;
    late FakeVocabularyRepository inner;
    late CachingVocabularyRepository repo;

    setUp(() {
      now = DateTime.utc(2026, 1, 1, 8, 0);
      inner = FakeVocabularyRepository(vocabularies: [makeVocabulary()]);
      repo = CachingVocabularyRepository(
        inner: inner,
        ttl: const Duration(minutes: 5),
        now: () => now,
      );
    });

    test('lần đầu gọi thật; trong TTL gọi lại → dùng cache', () async {
      final first = await repo.fetchAllActive();
      expect(inner.fetchAllActiveCalls, 1);
      expect(first.map((v) => v.id), ['w1']);

      final second = await repo.fetchAllActive();
      expect(inner.fetchAllActiveCalls, 1);
      expect(second.map((v) => v.id), ['w1']);
    });

    test('biên: tại đúng TTL → hết hạn → gọi lại', () async {
      await repo.fetchAllActive();
      now = now.add(const Duration(minutes: 5));
      await repo.fetchAllActive();
      expect(inner.fetchAllActiveCalls, 2);
    });

    test('biên: trước TTL 1ms → vẫn dùng cache', () async {
      await repo.fetchAllActive();
      now = now
          .add(const Duration(minutes: 5))
          .subtract(const Duration(milliseconds: 1));
      await repo.fetchAllActive();
      expect(inner.fetchAllActiveCalls, 1);
    });

    test('ngoài TTL → gọi lại và cập nhật cache mới', () async {
      await repo.fetchAllActive();
      inner.vocabularies = [makeVocabulary(id: 'w9', word: 'zebra')];
      now = now.add(const Duration(minutes: 5, seconds: 1));

      final result = await repo.fetchAllActive();
      expect(inner.fetchAllActiveCalls, 2);
      expect(result.map((v) => v.id), ['w9']);

      // Cache mới giờ chứa w9 (còn trong TTL).
      now = now.add(const Duration(minutes: 1));
      final cached = await repo.fetchAllActive();
      expect(inner.fetchAllActiveCalls, 2);
      expect(cached.map((v) => v.id), ['w9']);
    });

    test('single-flight: nhiều lời gọi đồng thời → 1 lần gọi thật', () async {
      final futures = [for (var i = 0; i < 5; i++) repo.fetchAllActive()];
      final results = await Future.wait(futures);
      expect(inner.fetchAllActiveCalls, 1);
      for (final r in results) {
        expect(r.map((v) => v.id), ['w1']);
      }
    });

    test('lỗi OfflineDataUnavailableException không cache, lần sau gọi lại', () async {
      inner.errorToThrow = const OfflineDataUnavailableException();
      await expectLater(
        repo.fetchAllActive(),
        throwsA(isA<OfflineDataUnavailableException>()),
      );
      expect(inner.fetchAllActiveCalls, 1);

      inner.errorToThrow = null;
      final result = await repo.fetchAllActive();
      expect(inner.fetchAllActiveCalls, 2);
      expect(result, hasLength(1));
    });

    test('lỗi generic không cache', () async {
      inner.errorToThrow = StateError('boom');
      await expectLater(repo.fetchAllActive(), throwsA(isA<StateError>()));
      expect(inner.fetchAllActiveCalls, 1);

      inner.errorToThrow = null;
      await repo.fetchAllActive();
      expect(inner.fetchAllActiveCalls, 2);
    });

    test('mỗi lần trả List độc lập: sửa list trả về không ảnh hưởng lần sau', () async {
      final first = await repo.fetchAllActive();
      first.clear();
      expect(first, isEmpty);

      final second = await repo.fetchAllActive();
      expect(second, hasLength(1));
      expect(inner.fetchAllActiveCalls, 1); // vẫn từ cache
    });

    test('rỗng thật (server) vẫn được cache', () async {
      inner.vocabularies = [];
      expect(await repo.fetchAllActive(), isEmpty);
      expect(await repo.fetchAllActive(), isEmpty);
      expect(inner.fetchAllActiveCalls, 1);
    });

    test('clear() → lần sau gọi lại', () async {
      await repo.fetchAllActive();
      repo.clear();
      await repo.fetchAllActive();
      expect(inner.fetchAllActiveCalls, 2);
    });

    test('clear() trong lúc fetch đang chạy: vẫn trả kết quả nhưng không ghi cache',
        () async {
      final gated = _GatedVocabularyRepository(vocabularies: [makeVocabulary()]);
      final r = CachingVocabularyRepository(
        inner: gated,
        ttl: const Duration(minutes: 5),
        now: () => now,
      );

      final pending = r.fetchAllActive(); // đang chờ gate
      r.clear(); // tăng thế hệ giữa chừng
      gated.gate.complete();

      final result = await pending;
      expect(result, hasLength(1)); // vẫn trả kết quả cho caller

      // Không ghi cache → gọi tiếp gọi lại thật.
      await r.fetchAllActive();
      expect(gated.fetchAllActiveCalls, 2);
    });

    test('các phương thức khác delegate thật, không cache', () async {
      await repo.fetchActiveByTopic('family');
      await repo.fetchActiveByTopic('family');
      expect(inner.fetchActiveByTopicCalls, 2);

      await repo.fetchVocabularyById('w1');
      await repo.fetchVocabularyById('w1');
      expect(inner.fetchVocabularyByIdCalls, 2);

      await repo.prefetchActiveVocabularies();
      expect(inner.prefetchActiveVocabulariesCalls, 1);

      // fetchAllActive cache không bị ảnh hưởng bởi các phương thức khác.
      await repo.fetchAllActive();
      await repo.fetchAllActive();
      expect(inner.fetchAllActiveCalls, 1);
    });
  });
}

