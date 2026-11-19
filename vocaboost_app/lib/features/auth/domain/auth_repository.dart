import '../../profile/domain/user_profile.dart';
import '../../profile/domain/user_profile_snapshot.dart';

/// Giao diện tầng dữ liệu Xác thực (P4).
///
/// Domain thuần Dart — cài đặt thật (Firebase) nằm ở tầng data.
abstract interface class AuthRepository {
  /// Stream uid của người dùng đang đăng nhập (null khi chưa đăng nhập).
  Stream<String?> observeAuthState();

  /// Đăng ký Email/Password và tạo hồ sơ users/{uid} nếu chưa có.
  Future<UserProfile> registerWithEmail({
    required String displayName,
    required String email,
    required String password,
  });

  /// Đăng nhập Email/Password.
  Future<UserProfile> signInWithEmail({required String email, required String password});

  /// Đăng nhập Google (tạo hồ sơ nếu lần đầu).
  Future<UserProfile> signInWithGoogle();

  /// Đăng xuất.
  Future<void> signOut();

  /// Đọc hồ sơ users/{uid}; null nếu document chưa tồn tại.
  Future<UserProfile?> fetchProfile(String uid);

  /// Theo dõi hồ sơ users/{uid} theo thời gian thực (doc chưa có → null),
  /// kèm nguồn dữ liệu (server/cache) để quyết định hành vi.
  Stream<UserProfileSnapshot> observeProfile(String uid);
}
