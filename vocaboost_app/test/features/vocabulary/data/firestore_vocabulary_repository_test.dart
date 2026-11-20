import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/vocabulary/data/firestore_vocabulary_repository.dart';

void main() {
  group('FirestoreVocabularyRepository', () {
    test('fetchActiveByTopic lọc đúng topicId + isActive và sắp theo word', () async {
      final db = FakeFirebaseFirestore();
      await db.collection('vocabularies').doc('w1').set(const {
        'id': 'w1',
        'word': 'mother',
        'meaning': 'mẹ',
        'ipa': '/ˈmʌðər/',
        'exampleEn': 'My mother cooks dinner.',
        'exampleVi': 'Mẹ tôi nấu bữa tối.',
        'topicId': 'family',
        'partOfSpeech': 'n',
        'cefr_level': 'A1',
        'isActive': true,
      });
      await db.collection('vocabularies').doc('w2').set(const {
        'id': 'w2',
        'word': 'father',
        'meaning': 'bố',
        'ipa': '/ˈfɑːðər/',
        'exampleEn': 'My father is tall.',
        'exampleVi': 'Bố tôi cao.',
        'topicId': 'family',
        'partOfSpeech': 'n',
        'cefr_level': 'A1',
        'isActive': true,
      });
      // Thuộc topic family nhưng bị ẩn → phải bị loại.
      await db.collection('vocabularies').doc('w3').set(const {
        'id': 'w3',
        'word': 'hidden',
        'meaning': 'ẩn',
        'ipa': '/ˈhɪdn/',
        'exampleEn': 'Hidden word.',
        'exampleVi': 'Từ ẩn.',
        'topicId': 'family',
        'partOfSpeech': 'adj',
        'cefr_level': 'A2',
        'isActive': false,
      });
      // Thuộc topic khác → không được lẫn vào.
      await db.collection('vocabularies').doc('w4').set(const {
        'id': 'w4',
        'word': 'flight',
        'meaning': 'chuyến bay',
        'ipa': '/flaɪt/',
        'exampleEn': 'The flight is late.',
        'exampleVi': 'Chuyến bay bị trễ.',
        'topicId': 'travel',
        'partOfSpeech': 'n',
        'cefr_level': 'A2',
        'isActive': true,
      });

      final repo = FirestoreVocabularyRepository(firestore: db);
      final words = await repo.fetchActiveByTopic('family');

      expect(words.map((w) => w.word), const ['father', 'mother']);
    });

    test('fetchVocabularyById trả đúng từ khi tồn tại', () async {
      final db = FakeFirebaseFirestore();
      await db.collection('vocabularies').doc('w1').set(const {
        'id': 'w1',
        'word': 'mother',
        'meaning': 'mẹ',
        'ipa': '/ˈmʌðər/',
        'exampleEn': 'My mother cooks dinner.',
        'exampleVi': 'Mẹ tôi nấu bữa tối.',
        'topicId': 'family',
        'partOfSpeech': 'n',
        'cefr_level': 'A1',
        'isActive': true,
      });

      final repo = FirestoreVocabularyRepository(firestore: db);
      final word = await repo.fetchVocabularyById('w1');

      expect(word, isNotNull);
      expect(word!.word, 'mother');
      expect(word.topicId, 'family');
    });

    test('fetchVocabularyById trả null khi document không tồn tại', () async {
      final db = FakeFirebaseFirestore();
      final repo = FirestoreVocabularyRepository(firestore: db);

      expect(await repo.fetchVocabularyById('missing'), isNull);
    });

    test('fetchActiveByTopic trả rỗng thật khi fromCache=false', () async {
      // Xem comment về giới hạn fake trong firestore_topic_repository_test.dart:
      // FakeFirebaseFirestore luôn sinh isFromCache=false nên nhánh ném
      // OfflineDataUnavailableException không test được bằng fake.
      final db = FakeFirebaseFirestore();
      final repo = FirestoreVocabularyRepository(firestore: db);

      final words = await repo.fetchActiveByTopic('family');

      expect(words, isEmpty);
    });
  });
}
