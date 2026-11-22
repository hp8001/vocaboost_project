import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/offline_data_policy.dart';
import '../domain/vocabulary.dart';
import '../domain/vocabulary_repository.dart';

/// Cài đặt [VocabularyRepository] trên Cloud Firestore.
///
/// - Luôn truy vấn kèm `where('isActive', isEqualTo: true)` (rules không tự lọc).
/// - Sắp xếp theo `word` ở phía Dart để thứ tự hiển thị ổn định.
class FirestoreVocabularyRepository implements VocabularyRepository {
  FirestoreVocabularyRepository({required this.firestore});

  final FirebaseFirestore firestore;

  @override
  Future<List<Vocabulary>> fetchActiveByTopic(String topicId) async {
    final snapshot = await firestore
        .collection('vocabularies')
        .where('topicId', isEqualTo: topicId)
        .where('isActive', isEqualTo: true)
        .get();

    ensureAvailable(
      isEmpty: snapshot.docs.isEmpty,
      fromCache: snapshot.metadata.isFromCache,
    );

    final vocabularies = snapshot.docs
        .map((doc) => Vocabulary.fromMap({...doc.data(), 'id': doc.id}))
        .toList();
    vocabularies.sort((a, b) => a.word.compareTo(b.word));
    return vocabularies;
  }

  @override
  Future<Vocabulary?> fetchVocabularyById(String id) async {
    try {
      final doc = await firestore.collection('vocabularies').doc(id).get();
      if (!doc.exists) {
        ensureAvailable(isEmpty: true, fromCache: doc.metadata.isFromCache);
        return null;
      }
      final data = doc.data();
      if (data == null) return null;
      return Vocabulary.fromMap({...data, 'id': doc.id});
    } on FirebaseException catch (e) {
      if (isOfflineErrorCode(e.code)) {
        throw const OfflineDataUnavailableException();
      }
      rethrow;
    }
  }

  @override
  Future<List<Vocabulary>> fetchAllActive() async {
    final snapshot = await firestore
        .collection('vocabularies')
        .where('isActive', isEqualTo: true)
        .get();

    ensureAvailable(
      isEmpty: snapshot.docs.isEmpty,
      fromCache: snapshot.metadata.isFromCache,
    );

    final vocabularies = snapshot.docs
        .map((doc) => Vocabulary.fromMap({...doc.data(), 'id': doc.id}))
        .toList();
    vocabularies.sort((a, b) => a.word.compareTo(b.word));
    return vocabularies;
  }

  @override
  Future<void> prefetchActiveVocabularies() async {
    await firestore
        .collection('vocabularies')
        .where('isActive', isEqualTo: true)
        .get(const GetOptions(source: Source.server));
  }
}
