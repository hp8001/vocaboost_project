import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/offline_constants.dart';
import '../domain/offline_data_policy.dart';
import '../domain/topic_repository.dart';
import '../domain/vocabulary_repository.dart';

/// Điều phối prefetch dữ liệu offline: tải sẵn topics/vocabularies (isActive)
/// từ server vào cache cục bộ, best-effort.
///
/// - Giới hạn 1 lần / 24 giờ (mốc UTC lưu SharedPreferences);
/// - Sau lần THẤT BẠI, không thử lại trong cùng phiên chạy app trong khoảng
///   [OfflineConstants.prefetchRetryCooldown];
/// - Chống chạy trùng: các lời gọi đồng thời chia sẻ chung một Future;
/// - Lỗi/offline/timeout → im lặng, không ném, không chặn UI, không cập nhật
///   mốc 24h (mốc chỉ ghi khi cả topics và vocabularies thành công).
class PrefetchCoordinator {
  PrefetchCoordinator({
    required this.prefs,
    required this.now,
    required this.topicRepository,
    required this.vocabularyRepository,
  });

  final SharedPreferences prefs;
  final DateTime Function() now;
  final TopicRepository topicRepository;
  final VocabularyRepository vocabularyRepository;

  Future<void>? _inFlight;
  DateTime? _lastFailureAt;

  /// Chạy prefetch nếu đến lượt. An toàn gọi nhiều lần: nếu một lần đang
  /// chạy, các lời gọi sau nhận về chính Future đó (chỉ chạy một lần).
  Future<void> runIfDue() {
    final existing = _inFlight;
    if (existing != null) return existing;
    final future = _run();
    _inFlight = future;
    return future.whenComplete(() {
      if (identical(_inFlight, future)) _inFlight = null;
    });
  }

  Future<void> _run() async {
    final nowUtc = now().toUtc();

    // Throttle 24h theo mốc thành công.
    final lastRunRaw = prefs.getString(OfflineConstants.prefetchLastRunKey);
    final lastRunUtc =
        lastRunRaw == null ? null : DateTime.tryParse(lastRunRaw);
    if (!shouldPrefetch(
      lastRunUtc,
      nowUtc,
      OfflineConstants.prefetchMinInterval,
    )) {
      return;
    }

    // Cooldown sau lần thất bại (trong cùng phiên chạy app).
    final lastFailure = _lastFailureAt;
    if (lastFailure != null &&
        nowUtc.difference(lastFailure) <
            OfflineConstants.prefetchRetryCooldown) {
      return;
    }

    try {
      await topicRepository
          .prefetchActiveTopics()
          .timeout(OfflineConstants.prefetchServerTimeout);
      await vocabularyRepository
          .prefetchActiveVocabularies()
          .timeout(OfflineConstants.prefetchServerTimeout);
      await prefs.setString(
        OfflineConstants.prefetchLastRunKey,
        nowUtc.toIso8601String(),
      );
      _lastFailureAt = null;
    } catch (_) {
      // Best-effort: im lặng, không ném, không cập nhật mốc thành công.
      _lastFailureAt = nowUtc;
    }
  }
}
