import '../../../core/constants/admin_constants.dart';

/// Sinh mã chủ đề (slug) từ tên tiếng Anh — đồng thời là doc id trong
/// collection `topics` (schema: `topics.doc_id = slug`).
///
/// Quy tắc: chữ thường; ký tự ngoài [a-z0-9] → '_'; gộp '_' liên tiếp;
/// cắt '_' hai đầu; tối đa [AdminConstants.topicSlugMaxLength] ký tự.
String slugifyTopicId(String nameEn) {
  var slug = nameEn.toLowerCase();
  slug = slug.replaceAll(RegExp(r'[^a-z0-9]'), '_');
  slug = slug.replaceAll(RegExp(r'_+'), '_');
  slug = slug.replaceAll(RegExp(r'^_+|_+$'), '');
  if (slug.length > AdminConstants.topicSlugMaxLength) {
    slug = slug.substring(0, AdminConstants.topicSlugMaxLength);
  }
  return slug;
}
