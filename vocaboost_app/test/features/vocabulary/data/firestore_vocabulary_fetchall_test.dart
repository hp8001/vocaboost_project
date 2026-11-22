import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/vocabulary/data/firestore_vocabulary_repository.dart';

Future<void> seedVocab(
  FakeFirebaseFirestore db,
  String id, {
  required String word,
  required String topicId,
  required bool isActive,
}) async {
  await db.collection('vocabularies').doc(id).set({
    'id': id,
    'word': word,
    'meaning': 'nghĩa',
    'ipa': '/x/',
    'exampleEn': 'Example.',
    'exampleVi': 'Ví dụ.',
    'topicId': topicId,
    'partOfSpeech': 'n',
    'cefr_level': 'A1',
    'isActive': isActive,
  });
}

void main() {
  group('FirestoreVocabularyRepository.fetchAllActive', () {
    test('chỉ trả isActive == true và sắp theo word', () async {
      final db = FakeFirebaseFirestore();
      await seedVocab(db, 'w1', word: 'mother', topicId: 'family', isActive: true);
      await seedVocab(db, 'w2', word: 'father', topicId: 'family', isActive: true);
      await seedVocab(db, 'w3', word: 'hidden', topicId: 'family', isActive: false);
      await seedVocab(db, 'w4', word: 'apple', topicId: 'travel', isActive: true);

      final repo = FirestoreVocabularyRepository(firestore: db);
      final all = await repo.fetchAllActive();

      expect(all.map((v) => v.word), ['apple', 'father', 'mother']);
    });

    test('rỗng thật (fromCache=false) trả []', () async {
      final db = FakeFirebaseFirestore();
      final repo = FirestoreVocabularyRepository(firestore: db);
      expect(await repo.fetchAllActive(), isEmpty);
    });
  });
}
