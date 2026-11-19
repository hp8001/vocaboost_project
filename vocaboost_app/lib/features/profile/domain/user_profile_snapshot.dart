import 'user_profile.dart';

/// Hồ sơ người dùng kèm nguồn dữ liệu tại thời điểm đọc.
///
/// - [profile]: hồ sơ (null nếu document `users/{uid}` chưa tồn tại).
/// - [fromCache]: true khi snapshot được phát từ cache cục bộ (chưa được server
///   xác nhận); false khi là dữ liệu từ server.
class UserProfileSnapshot {
  const UserProfileSnapshot({required this.profile, required this.fromCache});

  final UserProfile? profile;
  final bool fromCache;
}

/// Chính sách "tin cache không đối xứng" cho quyết định điều hướng/signOut.
///
/// Snapshot từ server luôn an toàn để hành động theo.
/// Snapshot từ cache chỉ được dùng làm hồ sơ tạm khi có dữ liệu hợp lệ để vào
/// /home và học offline: profile != null, role == 'learner', isDisabled == false.
/// Các trường hợp còn lại (doc chưa có, admin, hoặc đang bị khóa) phải BỎ QUA
/// và chờ snapshot server xác nhận — tránh đăng xuất nhầm / hiện UI admin thoáng
/// qua khi cache còn dữ liệu cũ (P4-fix3).
bool isSafeProvisional(UserProfileSnapshot snapshot) {
  if (!snapshot.fromCache) return true;
  final profile = snapshot.profile;
  return profile != null &&
      profile.role == 'learner' &&
      profile.isDisabled == false;
}
