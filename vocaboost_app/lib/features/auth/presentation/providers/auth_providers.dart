import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../profile/domain/user_profile.dart';
import '../../../profile/domain/user_profile_snapshot.dart';
import '../../data/firebase_auth_repository.dart';
import '../../domain/auth_repository.dart';
import '../auth_error_info.dart';

// ── Dependencies ──────────────────────────────────────────────
final firebaseAuthProvider = Provider<FirebaseAuth>((_) => FirebaseAuth.instance);
final firestoreProvider = Provider<FirebaseFirestore>((_) => FirebaseFirestore.instance);
final googleSignInProvider = Provider<GoogleSignIn>((_) => GoogleSignIn.instance);

/// Phải được override trong main() (xem main.dart).
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (_) => throw UnimplementedError('sharedPreferencesProvider phải được override trong main()'),
);

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => FirebaseAuthRepository(
    firebaseAuth: ref.watch(firebaseAuthProvider),
    firestore: ref.watch(firestoreProvider),
    googleSignIn: ref.watch(googleSignInProvider),
  ),
);

// ── Trạng thái xác thực ───────────────────────────────────────
/// Stream uid người dùng đang đăng nhập (null khi chưa đăng nhập).
final authStateProvider = StreamProvider<String?>(
  (ref) => ref.watch(authRepositoryProvider).observeAuthState(),
);

/// Hồ sơ users/{uid} của người dùng hiện tại (theo dõi realtime).
///
/// Là StreamProvider:
/// - uid null → phát null;
/// - uid đổi → hủy stream cũ, đăng ký lại stream của uid mới;
/// - doc chưa tồn tại → phát null (rồi tự cập nhật khi doc được tạo).
final currentUserProfileProvider = StreamProvider<UserProfile?>((ref) {
  final uid = ref.watch(authStateProvider).value;
  if (uid == null) return Stream.value(null);
  // Chính sách cache không đối xứng (xem isSafeProvisional): snapshot server
  // luôn dùng; snapshot cache chỉ dùng khi là hồ sơ learner hợp lệ (offline).
  return ref.watch(authRepositoryProvider).observeProfile(uid).where(
        (snapshot) => !snapshot.fromCache || isSafeProvisional(snapshot),
      ).map((snapshot) => snapshot.profile);
});

/// Cờ "đã xem onboarding" lưu trong shared_preferences.
final onboardingSeenProvider =
    NotifierProvider<OnboardingSeenNotifier, bool>(OnboardingSeenNotifier.new);

class OnboardingSeenNotifier extends Notifier<bool> {
  static const _key = 'onboarding_seen';

  @override
  bool build() => ref.watch(sharedPreferencesProvider).getBool(_key) ?? false;

  Future<void> markSeen() async {
    await ref.read(sharedPreferencesProvider).setBool(_key, true);
    state = true;
  }
}

// ── Controller thao tác xác thực ──────────────────────────────
final authControllerProvider =
    AsyncNotifierProvider<AuthController, void>(AuthController.new);

class AuthController extends AsyncNotifier<void> {
  @override
  Future<void> build() async {}

  Future<AuthErrorInfo?> loginWithEmail({
    required String email,
    required String password,
  }) =>
      _run(
        () => ref.read(authRepositoryProvider).signInWithEmail(
              email: email,
              password: password,
            ),
        isLogin: true,
      );

  Future<AuthErrorInfo?> register({
    required String displayName,
    required String email,
    required String password,
  }) =>
      _run(
        () => ref.read(authRepositoryProvider).registerWithEmail(
              displayName: displayName,
              email: email,
              password: password,
            ),
        isLogin: false,
      );

  Future<AuthErrorInfo?> signInWithGoogle() => _run(
        () => ref.read(authRepositoryProvider).signInWithGoogle(),
        isLogin: true,
      );

  Future<void> signOut() async {
    await ref.read(authRepositoryProvider).signOut();
  }

  Future<AuthErrorInfo?> _run(
    Future<Object?> Function() action, {
    required bool isLogin,
  }) async {
    state = const AsyncLoading();
    try {
      await action();
      state = const AsyncData(null);
      return null;
    } catch (e, stackTrace) {
      final info = classifyAuthError(e, isLogin: isLogin);
      if (info.isSilent) {
        state = const AsyncData(null);
        return null;
      }
      state = AsyncError(e, stackTrace);
      return info;
    }
  }
}
