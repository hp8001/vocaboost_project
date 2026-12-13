import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vocaboost_app/features/admin/data/firestore_admin_vocab_repository.dart';
import 'package:vocaboost_app/features/admin/domain/admin_topic_repository.dart';
import 'package:vocaboost_app/features/admin/domain/admin_vocab_repository.dart';
import 'package:vocaboost_app/features/vocabulary/domain/topic.dart';
import 'package:vocaboost_app/features/vocabulary/domain/vocabulary.dart';

Topic _topic({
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

Vocabulary _word({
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

Future<void> _seedTopic(FakeFirebaseFirestore db, Topic t) =>
    db.collection('topics').doc(t.id).set(t.toMap());

Future<void> _seedWord(FakeFirebaseFirestore db, Vocabulary v) =>
    db.collection('vocabularies').doc(v.id).set(v.toMap());

Future<int> _totalWords(FakeFirebaseFirestore db, String topicId) async {
  final snap = await db.collection('topics').doc(topicId).get();
  return snap.data()!['totalWords'] as int;
}

void main() {
  group('FirestoreAdminVocabRepository.fetchByTopic', () {
    test('lọc đúng topicId, kể cả từ ẩn', () async {
      final db = FakeFirebaseFirestore();
      await _seedTopic(db, _topic());
      await _seedWord(db, _word(id: 'w1', isActive: true));
      await _seedWord(db, _word(id: 'w2', isActive: false));
      await _seedWord(db, _word(id: 'w3', topicId: 'travel'));

      final words = await FirestoreAdminVocabRepository(db).fetchByTopic('family');
      expect(words.map((w) => w.id).toList(), ['w1', 'w2']);
      expect(words[1].isActive, isFalse);
    });

    test('field cefr_level đọc đúng tên', () async {
      final db = FakeFirebaseFirestore();
      await _seedTopic(db, _topic());
      await _seedWord(db, _word(id: 'w1'));
      final words = await FirestoreAdminVocabRepository(db).fetchByTopic('family');
      expect(words.single.cefrLevel, 'A1');
    });
  });

  group('FirestoreAdminVocabRepository.createVocabulary', () {
    test('chủ đề thiếu → TopicNotFoundException và không ghi gì', () async {
      final db = FakeFirebaseFirestore();
      final repo = FirestoreAdminVocabRepository(db);
      await expectLater(
        repo.createVocabulary(
          word: 'mother', meaning: 'mẹ', ipa: '/x/', exampleEn: 'e',
          exampleVi: 'v', topicId: 'missing', partOfSpeech: 'n',
          cefrLevel: 'A1', isActive: true,
        ),
        throwsA(isA<TopicNotFoundException>()),
      );
      final all = await db.collection('vocabularies').get();
      expect(all.docs, isEmpty);
    });

    test('tạo active → doc id tự sinh + field id = doc id + totalWords +1', () async {
      final db = FakeFirebaseFirestore();
      await _seedTopic(db, _topic(totalWords: 5));
      await FirestoreAdminVocabRepository(db).createVocabulary(
        word: 'mother', meaning: 'mẹ', ipa: '/ˈmʌðər/', exampleEn: 'e',
        exampleVi: 'v', topicId: 'family', partOfSpeech: 'n',
        cefrLevel: 'A1', isActive: true,
      );

      final all = await db.collection('vocabularies').get();
      expect(all.docs, hasLength(1));
      final data = all.docs.single.data();
      expect(data['id'], all.docs.single.id);
      expect(data['word'], 'mother');
      expect(data['topicId'], 'family');
      expect(data['cefr_level'], 'A1');
      expect(data['partOfSpeech'], 'n');
      expect(data['isActive'], isTrue);
      expect(await _totalWords(db, 'family'), 6);
    });

    test('tạo inactive → totalWords nguyên', () async {
      final db = FakeFirebaseFirestore();
      await _seedTopic(db, _topic(totalWords: 5));
      await FirestoreAdminVocabRepository(db).createVocabulary(
        word: 'mother', meaning: 'mẹ', ipa: '/x/', exampleEn: 'e',
        exampleVi: 'v', topicId: 'family', partOfSpeech: 'n',
        cefrLevel: 'A1', isActive: false,
      );
      expect(await _totalWords(db, 'family'), 5);
    });
  });

  group('FirestoreAdminVocabRepository.updateVocabulary', () {
    test('từ không tồn tại → VocabularyNotFoundException', () async {
      final db = FakeFirebaseFirestore();
      await _seedTopic(db, _topic());
      await expectLater(
        FirestoreAdminVocabRepository(db).updateVocabulary(_word(id: 'ghost')),
        throwsA(isA<VocabularyNotFoundException>()),
      );
    });

    test('không đổi isActive → totalWords nguyên, chỉ update 8 trường', () async {
      final db = FakeFirebaseFirestore();
      await _seedTopic(db, _topic(totalWords: 2));
      await _seedWord(db, _word(id: 'w1', isActive: true));

      await FirestoreAdminVocabRepository(db).updateVocabulary(
        _word(id: 'w1', word: 'mom', isActive: true),
      );

      final data = (await db.collection('vocabularies').doc('w1').get()).data()!;
      expect(data['word'], 'mom');
      expect(data['id'], 'w1');
      expect(data['topicId'], 'family');
      expect(data['meaning'], 'mẹ');
      expect(data['ipa'], '/ˈmʌðər/');
      expect(data['exampleEn'], 'My mother cooks dinner.');
      expect(data['exampleVi'], 'Mẹ tôi nấu bữa tối.');
      expect(data['partOfSpeech'], 'n');
      expect(data['cefr_level'], 'A1');
      expect(data['isActive'], isTrue);
      expect(await _totalWords(db, 'family'), 2);
    });

    test('false → true: totalWords +1', () async {
      final db = FakeFirebaseFirestore();
      await _seedTopic(db, _topic(totalWords: 3));
      await _seedWord(db, _word(id: 'w1', isActive: false));

      await FirestoreAdminVocabRepository(db).updateVocabulary(
        _word(id: 'w1', isActive: true),
      );
      expect(await _totalWords(db, 'family'), 4);
    });

    test('true → false: totalWords −1', () async {
      final db = FakeFirebaseFirestore();
      await _seedTopic(db, _topic(totalWords: 3));
      await _seedWord(db, _word(id: 'w1', isActive: true));

      await FirestoreAdminVocabRepository(db).updateVocabulary(
        _word(id: 'w1', isActive: false),
      );
      expect(await _totalWords(db, 'family'), 2);
    });

    test('true → false khi totalWords 0 → không âm', () async {
      final db = FakeFirebaseFirestore();
      await _seedTopic(db, _topic(totalWords: 0));
      await _seedWord(db, _word(id: 'w1', isActive: true));

      await FirestoreAdminVocabRepository(db).updateVocabulary(
        _word(id: 'w1', isActive: false),
      );
      expect(await _totalWords(db, 'family'), 0);
    });

    test('đổi isActive nhưng chủ đề thiếu → TopicNotFoundException, không ghi', () async {
      final db = FakeFirebaseFirestore();
      await _seedWord(db, _word(id: 'w1', isActive: false)); // không có topic

      await expectLater(
        FirestoreAdminVocabRepository(db).updateVocabulary(
          _word(id: 'w1', isActive: true),
        ),
        throwsA(isA<TopicNotFoundException>()),
      );
      final data = (await db.collection('vocabularies').doc('w1').get()).data()!;
      expect(data['isActive'], isFalse); // không ghi gì
    });

    test('không đổi topicId/id khi sửa (topicId giữ nguyên)', () async {
      final db = FakeFirebaseFirestore();
      await _seedTopic(db, _topic());
      await _seedWord(db, _word(id: 'w1', topicId: 'family'));

      await FirestoreAdminVocabRepository(db).updateVocabulary(
        _word(id: 'w1', word: 'mother2', topicId: 'travel', isActive: true),
      );
      final data = (await db.collection('vocabularies').doc('w1').get()).data()!;
      expect(data['topicId'], 'family'); // không đổi
      expect(data['id'], 'w1');
    });
  });

  group('FirestoreAdminVocabRepository.setActive', () {
    test('±1 đúng khi bật/tắt', () async {
      final db = FakeFirebaseFirestore();
      await _seedTopic(db, _topic(totalWords: 2));
      await _seedWord(db, _word(id: 'w1', isActive: false));

      await FirestoreAdminVocabRepository(db).setActive(wordId: 'w1', active: true);
      expect(await _totalWords(db, 'family'), 3);

      await FirestoreAdminVocabRepository(db).setActive(wordId: 'w1', active: false);
      expect(await _totalWords(db, 'family'), 2);
    });

    test('từ thiếu → VocabularyNotFoundException', () async {
      final db = FakeFirebaseFirestore();
      await _seedTopic(db, _topic());
      await expectLater(
        FirestoreAdminVocabRepository(db).setActive(wordId: 'ghost', active: true),
        throwsA(isA<VocabularyNotFoundException>()),
      );
    });

    test('chủ đề thiếu khi đổi → TopicNotFoundException', () async {
      final db = FakeFirebaseFirestore();
      await _seedWord(db, _word(id: 'w1', isActive: false));
      await expectLater(
        FirestoreAdminVocabRepository(db).setActive(wordId: 'w1', active: true),
        throwsA(isA<TopicNotFoundException>()),
      );
    });
  });

  group('FirestoreAdminVocabRepository.deleteVocabulary', () {
    test('xóa từ active → doc mất + totalWords −1', () async {
      final db = FakeFirebaseFirestore();
      await _seedTopic(db, _topic(totalWords: 5));
      await _seedWord(db, _word(id: 'w1', isActive: true));

      await FirestoreAdminVocabRepository(db).deleteVocabulary('w1');
      final exists = await db
          .collection('vocabularies')
          .doc('w1')
          .get()
          .then((s) => s.exists);
      expect(exists, isFalse);
      expect(await _totalWords(db, 'family'), 4);
    });

    test('xóa từ inactive → totalWords nguyên', () async {
      final db = FakeFirebaseFirestore();
      await _seedTopic(db, _topic(totalWords: 5));
      await _seedWord(db, _word(id: 'w1', isActive: false));

      await FirestoreAdminVocabRepository(db).deleteVocabulary('w1');
      expect(await _totalWords(db, 'family'), 5);
    });

    test('chủ đề đã mất + từ active → vẫn xóa từ (không chặn)', () async {
      final db = FakeFirebaseFirestore();
      await _seedWord(db, _word(id: 'w1', isActive: true)); // không có topic
      await FirestoreAdminVocabRepository(db).deleteVocabulary('w1');
      final exists = await db
          .collection('vocabularies')
          .doc('w1')
          .get()
          .then((s) => s.exists);
      expect(exists, isFalse);
    });

    test('từ thiếu → VocabularyNotFoundException', () async {
      final db = FakeFirebaseFirestore();
      await _seedTopic(db, _topic());
      await expectLater(
        FirestoreAdminVocabRepository(db).deleteVocabulary('ghost'),
        throwsA(isA<VocabularyNotFoundException>()),
      );
    });
  });
}


