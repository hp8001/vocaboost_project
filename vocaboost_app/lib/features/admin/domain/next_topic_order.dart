import '../../../core/constants/admin_constants.dart';
import '../../vocabulary/domain/topic.dart';

/// Gợi ý thứ tự hiển thị cho chủ đề mới: max(order) + 1, hoặc
/// [AdminConstants.topicMinOrder] khi danh sách rỗng.
int nextTopicOrder(List<Topic> topics) {
  if (topics.isEmpty) return AdminConstants.topicMinOrder;
  var max = AdminConstants.topicMinOrder;
  for (final topic in topics) {
    if (topic.order > max) max = topic.order;
  }
  return max + 1;
}
