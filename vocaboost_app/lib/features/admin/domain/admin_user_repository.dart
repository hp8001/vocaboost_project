import 'admin_user_summary.dart';

/// Giao diện tầng dữ liệu Quản trị — người dùng.
///
/// Domain thuần Dart — cài đặt thật (Firestore) nằm ở tầng data.
abstract interface class AdminUserRepository {
  /// Đọc danh sách người dùng (đã sắp xếp + giới hạn theo hằng số admin).
  Future<List<AdminUserSummary>> fetchUsers();

  /// Khóa (disabled = true) / mở khóa (disabled = false) một tài khoản.
  /// Chỉ đổi đúng một trường `isDisabled` (khớp firestore.rules).
  Future<void> setDisabled({required String uid, required bool disabled});
}
