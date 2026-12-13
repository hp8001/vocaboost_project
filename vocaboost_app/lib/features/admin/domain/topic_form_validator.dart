import '../../../core/constants/admin_constants.dart';
import 'slugify_topic_id.dart';

/// Validate form chủ đề (A04) — trả map lỗi theo trường (key `nameVi` /
/// `nameEn` / `order`); rỗng khi hợp lệ.
///
/// - [isCreate] = true: bắt buộc tên tiếng Anh sinh được slug; lỗi riêng khi
///   slug rỗng. Khi SỬA, slug không được kiểm tra (id không đổi).
/// - Thứ tự: để trống / không phải số nguyên (vd. số thập phân) / < 1
///   → mỗi trường hợp một lỗi riêng.
Map<String, String> validateTopicForm({
  required String nameVi,
  required String nameEn,
  required String orderInput,
  required bool isCreate,
}) {
  final errors = <String, String>{};
  final vi = nameVi.trim();
  final en = nameEn.trim();

  if (vi.isEmpty) {
    errors['nameVi'] = 'Vui lòng nhập tên tiếng Việt.';
  } else if (vi.length > AdminConstants.topicNameMaxLength) {
    errors['nameVi'] =
        'Tên tiếng Việt không được quá ${AdminConstants.topicNameMaxLength} ký tự.';
  }

  if (en.isEmpty) {
    errors['nameEn'] = 'Vui lòng nhập tên tiếng Anh.';
  } else if (en.length > AdminConstants.topicNameMaxLength) {
    errors['nameEn'] =
        'Tên tiếng Anh không được quá ${AdminConstants.topicNameMaxLength} ký tự.';
  } else if (isCreate && slugifyTopicId(en).isEmpty) {
    errors['nameEn'] = 'Tên tiếng Anh cần có chữ cái hoặc số (a–z, 0–9).';
  }

  final orderText = orderInput.trim();
  if (orderText.isEmpty) {
    errors['order'] = 'Vui lòng nhập thứ tự hiển thị.';
  } else {
    final order = int.tryParse(orderText);
    if (order == null) {
      errors['order'] = 'Thứ tự phải là số nguyên.';
    } else if (order < AdminConstants.topicMinOrder) {
      errors['order'] =
          'Thứ tự phải lớn hơn hoặc bằng ${AdminConstants.topicMinOrder}.';
    }
  }

  return errors;
}
