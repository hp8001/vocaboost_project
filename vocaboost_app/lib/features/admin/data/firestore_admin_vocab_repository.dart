import 'package:cloud_firestore/cloud_firestore.dart';

import '../../vocabulary/domain/topic.dart';
import '../../vocabulary/domain/vocabulary.dart';
import '../domain/admin_topic_repository.dart' show TopicNotFoundException;
import '../domain/admin_vocab_repository.dart';
import '../domain/apply_total_words_delta.dart';

/// Cài đặt Firestore cho [AdminVocabRepository] (A03).
///
/// - Mọi thao tác ghi dùng runTransaction: ĐỌC trước rồi mới GHI
///   (không WriteBatch, không FieldValue.increment).
/// - Đọc luôn dùng Source.server.
class FirestoreAdminVocabRepository implements AdminVocabRepository {
  FirestoreAdminVocabRepository(this.firestore);

  final FirebaseFirestore firestore;

  CollectionReference<Map<String, dynamic>> get _words =>
      firestore.collection('vocabularies');

  DocumentReference<Map<String, dynamic>> _topicRef(String topicId) =>
      firestore.collection('topics').doc(topicId);

  @override
  Future<List<Vocabulary>> fetchByTopic(String topicId) async {
    final snapshot = await _words
        .where('topicId', isEqualTo: topicId)
        .get(const GetOptions(source: Source.server));
    return snapshot.docs.map((doc) => Vocabulary.fromMap(doc.data())).toList();
  }

  @override
  Future<Vocabulary?> fetchById(String wordId) async {
    final doc =
        await _words.doc(wordId).get(const GetOptions(source: Source.server));
    if (!doc.exists) return null;
    return Vocabulary.fromMap(doc.data()!);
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
    await firestore.runTransaction((tx) async {
      final topicSnap = await tx.get(_topicRef(topicId));
      if (!topicSnap.exists) throw TopicNotFoundException(topicId);
      final topic = Topic.fromMap(topicSnap.data()!);

      // id = doc id tự sinh; field 'id' = doc id.
      final docRef = _words.doc();
      tx.set(docRef, <String, dynamic>{
        'id': docRef.id,
        'word': word,
        'meaning': meaning,
        'ipa': ipa,
        'exampleEn': exampleEn,
        'exampleVi': exampleVi,
        'topicId': topicId,
        'partOfSpeech': partOfSpeech,
        'cefr_level': cefrLevel,
        'isActive': isActive,
      });

      if (isActive) {
        tx.update(_topicRef(topicId), {
          'totalWords': applyTotalWordsDelta(topic.totalWords, 1),
        });
      }
    });
  }

  @override
  Future<void> updateVocabulary(Vocabulary vocabulary) async {
    await firestore.runTransaction((tx) async {
      final wordSnap = await tx.get(_words.doc(vocabulary.id));
      if (!wordSnap.exists) throw VocabularyNotFoundException(vocabulary.id);
      final wasActive = (wordSnap.data()!['isActive'] as bool?) ?? false;
      final delta = totalWordsDelta(
        wasActive: wasActive,
        willBeActive: vocabulary.isActive,
      );

      // Đọc chủ đề TRƯỚC khi ghi nếu cần cập nhật totalWords.
      Topic? topic;
      if (delta != 0) {
        final topicSnap = await tx.get(_topicRef(vocabulary.topicId));
        if (!topicSnap.exists) throw TopicNotFoundException(vocabulary.topicId);
        topic = Topic.fromMap(topicSnap.data()!);
      }

      // Chỉ update 8 trường — không id/topicId.
      tx.update(_words.doc(vocabulary.id), <String, dynamic>{
        'word': vocabulary.word,
        'meaning': vocabulary.meaning,
        'ipa': vocabulary.ipa,
        'exampleEn': vocabulary.exampleEn,
        'exampleVi': vocabulary.exampleVi,
        'partOfSpeech': vocabulary.partOfSpeech,
        'cefr_level': vocabulary.cefrLevel,
        'isActive': vocabulary.isActive,
      });

      if (delta != 0) {
        tx.update(_topicRef(vocabulary.topicId), {
          'totalWords': applyTotalWordsDelta(topic!.totalWords, delta),
        });
      }
    });
  }

  @override
  Future<void> setActive({required String wordId, required bool active}) async {
    await firestore.runTransaction((tx) async {
      final wordSnap = await tx.get(_words.doc(wordId));
      if (!wordSnap.exists) throw VocabularyNotFoundException(wordId);
      final data = wordSnap.data()!;
      final wasActive = (data['isActive'] as bool?) ?? false;
      final delta =
          totalWordsDelta(wasActive: wasActive, willBeActive: active);
      final topicId = data['topicId'] as String;

      Topic? topic;
      if (delta != 0) {
        final topicSnap = await tx.get(_topicRef(topicId));
        if (!topicSnap.exists) throw TopicNotFoundException(topicId);
        topic = Topic.fromMap(topicSnap.data()!);
      }

      tx.update(_words.doc(wordId), <String, dynamic>{'isActive': active});

      if (delta != 0) {
        tx.update(_topicRef(topicId), {
          'totalWords': applyTotalWordsDelta(topic!.totalWords, delta),
        });
      }
    });
  }

  @override
  Future<void> deleteVocabulary(String wordId) async {
    await firestore.runTransaction((tx) async {
      final wordSnap = await tx.get(_words.doc(wordId));
      if (!wordSnap.exists) throw VocabularyNotFoundException(wordId);
      final data = wordSnap.data()!;
      final wasActive = (data['isActive'] as bool?) ?? false;

      // Đọc chủ đề TRƯỚC khi xóa từ nếu cần cập nhật totalWords.
      DocumentSnapshot<Map<String, dynamic>>? topicSnap;
      if (wasActive) {
        topicSnap = await tx.get(_topicRef(data['topicId'] as String));
      }

      tx.delete(_words.doc(wordId));

      // Chủ đề đã mất → vẫn xóa từ (không chặn).
      if (wasActive && topicSnap!.exists) {
        final topic = Topic.fromMap(topicSnap.data()!);
        tx.update(_topicRef(data['topicId'] as String), {
          'totalWords': applyTotalWordsDelta(topic.totalWords, -1),
        });
      }
    });
  }
}

