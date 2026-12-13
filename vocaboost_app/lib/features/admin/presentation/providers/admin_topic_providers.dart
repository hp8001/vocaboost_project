import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/admin_constants.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../vocabulary/domain/topic.dart';
import '../../data/firestore_admin_topic_repository.dart';
import '../../domain/admin_topic_repository.dart';
import 'admin_providers.dart';

final adminTopicRepositoryProvider = Provider<AdminTopicRepository>(
  (ref) => FirestoreAdminTopicRepository(ref.watch(firestoreProvider)),
);

/// Danh sách TẤT CẢ chủ đề (kể cả ẩn) cho màn quản trị.
final adminTopicsProvider = AsyncNotifierProvider.autoDispose<
    AdminTopicsNotifier, List<Topic>>(AdminTopicsNotifier.new);

/// Một chủ đề theo id (form sửa).
final adminTopicByIdProvider =
    FutureProvider.autoDispose.family<Topic?, String>(
  (ref, topicId) =>
      ref.watch(adminTopicRepositoryProvider).fetchTopicById(topicId),
);

class AdminTopicsNotifier extends AsyncNotifier<List<Topic>> {
  @override
  Future<List<Topic>> build() =>
      ref.read(adminTopicRepositoryProvider).fetchTopics();

  /// Ẩn/hiện chủ đề với cập nhật lạc quan đúng phần tử `topicId`
  /// (cùng mẫu AdminUsersNotifier.setDisabled): thành công giữ giá trị mới;
  /// lỗi/hết giờ chỉ hoàn lại ĐÚNG phần tử đó.
  Future<AdminToggleResult> setActive({
    required String topicId,
    required bool active,
  }) async {
    final current = state.value;
    if (current == null) return AdminToggleResult.error;
    final index = current.indexWhere((t) => t.id == topicId);
    if (index < 0) return AdminToggleResult.error;

    state = AsyncData([...current]..[index] = _withActive(current[index], active));

    try {
      await ref
          .read(adminTopicRepositoryProvider)
          .setActive(topicId: topicId, active: active)
          .timeout(AdminConstants.writeTimeout);
      return AdminToggleResult.success;
    } on TimeoutException {
      _revertElement(topicId, active);
      return AdminToggleResult.timeout;
    } catch (_) {
      _revertElement(topicId, active);
      return AdminToggleResult.error;
    }
  }

  void _revertElement(String topicId, bool attemptedActive) {
    final latest = state.value;
    if (latest == null) return;
    final i = latest.indexWhere((t) => t.id == topicId);
    if (i < 0) return;
    state = AsyncData(
      [...latest]..[i] = _withActive(latest[i], !attemptedActive),
    );
  }

  static Topic _withActive(Topic topic, bool active) => Topic(
        id: topic.id,
        nameVi: topic.nameVi,
        nameEn: topic.nameEn,
        icon: topic.icon,
        totalWords: topic.totalWords,
        order: topic.order,
        isActive: active,
      );
}
