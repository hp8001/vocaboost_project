import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/utils/clock.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/vocabulary/data/caching_vocabulary_repository.dart';
import 'package:vocaboost_app/features/vocabulary/presentation/providers/vocabulary_providers.dart';

void main() {
  group('vocabularyRepositoryProvider (production)', () {
    test('không autoDispose: đọc lại không listener → cùng thể hiện + cache còn',
        () async {
      final db = FakeFirebaseFirestore();
      await db.collection('vocabularies').doc('w1').set({
        'id': 'w1',
        'word': 'mother',
        'meaning': 'mẹ',
        'ipa': '/x/',
        'exampleEn': 'Example.',
        'exampleVi': 'Ví dụ.',
        'topicId': 'family',
        'partOfSpeech': 'n',
        'cefr_level': 'A1',
        'isActive': true,
      });

      final container = ProviderContainer(
        overrides: [
          authStateProvider.overrideWith((ref) => const Stream<String?>.empty()),
          firestoreProvider.overrideWithValue(db),
          nowProvider.overrideWithValue(() => DateTime.utc(2026, 1, 1, 8, 0)),
        ],
      );
      addTearDown(container.dispose);

      // Không có listener (chỉ read) → vẫn cùng thể hiện (provider không autoDispose).
      final r1 = container.read(vocabularyRepositoryProvider);
      final r2 = container.read(vocabularyRepositoryProvider);
      expect(identical(r1, r2), isTrue);
      expect(r1, isA<CachingVocabularyRepository>());

      final first = await r1.fetchAllActive();
      expect(first.map((v) => v.id), ['w1']);

      // Cache còn: xóa từ trong DB rồi đọc lại vẫn trả ['w1'] (không đọc lại DB).
      await db.collection('vocabularies').doc('w1').delete();
      final second = await r2.fetchAllActive();
      expect(second.map((v) => v.id), ['w1']);
    });

    test('đổi uid (đăng nhập) → tạo thể hiện mới (cache cũ bị bỏ)', () async {
      final uidController = StreamController<String?>.broadcast();
      addTearDown(uidController.close);

      final container = ProviderContainer(
        overrides: [
          authStateProvider.overrideWith((ref) => uidController.stream),
          firestoreProvider.overrideWithValue(FakeFirebaseFirestore()),
          nowProvider.overrideWithValue(() => DateTime.utc(2026, 1, 1, 8, 0)),
        ],
      );
      addTearDown(container.dispose);

      // Giữ authStateProvider có listener để subscription luôn active.
      final sub = container.listen(authStateProvider, (_, _) {});
      addTearDown(sub.close);

      uidController.add(null);
      await container.pump();
      final r1 = container.read(vocabularyRepositoryProvider);

      uidController.add('u1');
      await container.pump();
      // Xác nhận authStateProvider đã phản ánh uid mới trước khi đọc lại repo.
      expect(container.read(authStateProvider).value, 'u1');
      final r2 = container.read(vocabularyRepositoryProvider);

      expect(identical(r1, r2), isFalse);
    });
  });
}
