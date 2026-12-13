import 'admin_user_summary.dart';

/// Lọc danh sách người dùng theo từ khóa tìm kiếm (phía client).
///
/// Quy tắc: trim, không phân biệt hoa/thường, "chứa" (contains) trong
/// displayName HOẶC email; không bỏ dấu; query rỗng → trả về tất cả.
List<AdminUserSummary> filterAdminUsers(
  List<AdminUserSummary> users,
  String query,
) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return List.unmodifiable(users);
  return users
      .where(
        (u) =>
            u.displayName.toLowerCase().contains(q) ||
            u.email.toLowerCase().contains(q),
      )
      .toList();
}
