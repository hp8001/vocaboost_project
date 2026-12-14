import '../domain/vocabulary.dart';
import '../domain/vocabulary_repository.dart';

/// Interface để xóa cache trong bộ nhớ của [CachingVocabularyRepository].
///
/// Chỉ [CachingVocabularyRepository] implement; các repo khác (vd. fake trong
/// test) không cần — Home gọi `clear()` chỉ khi repo là [VocabularyCache].
abstract interface class VocabularyCache {
  void clear();
}

/// Lớp bọc ngoài [VocabularyRepository]: CHỈ cache kết quả `fetchAllActive()`
/// trong bộ nhớ (TTL [VocabularyCacheConstants.fetchAllActiveTtl]).
///
/// - Mọi phương thức khác gọi thẳng repository gốc (không cache).
/// - Single-flight: nhiều lời gọi `fetchAllActive()` cùng lúc dùng chung một
///   lời gọi thật.
/// - LỖI không được cache (kể cả OfflineDataUnavailableException) — ném nguyên
///   vẹn, lời gọi sau gọi lại thật.
/// - Mỗi lời gọi trả về một List MỚI, thay đổi được (List.of) — không nơi nào
///   sort/sửa tại chỗ làm hỏng cache.
/// - Chống race bằng bộ đếm thế hệ: `clear()` tăng thế hệ; lời gọi đang chạy
///   chỉ ghi _cache/_loadedAt nếu thế hệ chưa đổi (nếu đổi thì vẫn trả kết quả
///   cho caller nhưng KHÔNG ghi cache).
class CachingVocabularyRepository implements VocabularyRepository, VocabularyCache {
  CachingVocabularyRepository({
    required this.inner,
    required this.ttl,
    required this.now,
  });

  final VocabularyRepository inner;
  final Duration ttl;
  final DateTime Function() now;

  List<Vocabulary>? _cache;
  DateTime? _loadedAt;
  Future<List<Vocabulary>>? _inFlight;
  int _generation = 0;

  /// Cache hợp lệ khi còn trong TTL (tại đúng TTL là hết hạn).
  bool get _isCacheValid {
    final cache = _cache;
    final loadedAt = _loadedAt;
    if (cache == null || loadedAt == null) return false;
    return now().isBefore(loadedAt.add(ttl));
  }

  @override
  Future<List<Vocabulary>> fetchAllActive() {
    if (_isCacheValid) {
      return Future.value(List.of(_cache!));
    }
    final existing = _inFlight;
    if (existing != null) return existing;

    final generation = _generation;
    final future = _fetchAllActive(generation);
    _inFlight = future;
    return future.whenComplete(() {
      if (identical(_inFlight, future)) _inFlight = null;
    });
  }

  Future<List<Vocabulary>> _fetchAllActive(int generation) async {
    final result = await inner.fetchAllActive();
    // _loadedAt = thời điểm HOÀN TẤT tải — gọi now() sau khi fetch xong.
    final loadedAt = now();
    if (generation == _generation) {
      _cache = List.unmodifiable(result);
      _loadedAt = loadedAt;
    }
    return List.of(result);
  }

  @override
  void clear() {
    _generation++;
    _cache = null;
    _loadedAt = null;
  }

  @override
  Future<List<Vocabulary>> fetchActiveByTopic(String topicId) =>
      inner.fetchActiveByTopic(topicId);

  @override
  Future<Vocabulary?> fetchVocabularyById(String id) =>
      inner.fetchVocabularyById(id);

  @override
  Future<void> prefetchActiveVocabularies() => inner.prefetchActiveVocabularies();
}
