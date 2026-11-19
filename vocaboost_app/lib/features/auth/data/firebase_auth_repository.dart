import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../profile/domain/user_profile.dart';
import '../../profile/domain/user_profile_snapshot.dart';
import '../domain/auth_repository.dart';
import 'firestore_profile_source.dart';

/// Cài đặt [AuthRepository] dùng Firebase Authentication + Cloud Firestore.
///
/// - Đăng ký Email/Password: tạo Firebase Auth user rồi tạo document
///   `users/{uid}` đủ field theo firestore_schema.users.
/// - Google Sign-In: dùng API hiện hành của google_sign_in 7.2.0
///   (singleton [GoogleSignIn.instance] → `initialize()` → `authenticate()`
///   → `account.authentication.idToken` → Firebase credential).
class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository({
    required this.firebaseAuth,
    required this.firestore,
    required this.googleSignIn,
  }) : _profileSource = FirestoreProfileSource(firestore);

  final FirebaseAuth firebaseAuth;
  final FirebaseFirestore firestore;
  final GoogleSignIn googleSignIn;

  /// Hồ sơ users/{uid} — tách riêng để dễ kiểm thử với FakeFirebaseFirestore.
  final FirestoreProfileSource _profileSource;

  @override
  Stream<String?> observeAuthState() =>
      firebaseAuth.authStateChanges().map((user) => user?.uid);

  @override
  Future<UserProfile> registerWithEmail({
    required String displayName,
    required String email,
    required String password,
  }) async {
    final credential = await firebaseAuth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    final user = credential.user!;
    await _profileSource.ensureProfileCreated(
      uid: user.uid,
      email: user.email ?? '',
      displayName: displayName,
    );
    return _requireProfile(user.uid);
  }

  @override
  Future<UserProfile> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final credential = await firebaseAuth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    final user = credential.user!;
    // Tự chữa: tài khoản đã có Auth nhưng thiếu hồ sơ users/{uid}
    // (ví dụ đăng ký bị gián đoạn) vẫn được tạo hồ sơ khi đăng nhập.
    await _profileSource.ensureProfileCreated(
      uid: user.uid,
      email: user.email ?? '',
    );
    return _requireProfile(user.uid);
  }

  @override
  Future<UserProfile> signInWithGoogle() async {
    // Phiên bản 7.2.0: bắt buộc gọi initialize() trước các phương thức khác.
    await googleSignIn.initialize();
    final account = await googleSignIn.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null) {
      throw StateError('Không lấy được token xác thực từ Google.');
    }
    final userCredential = await firebaseAuth.signInWithCredential(
      GoogleAuthProvider.credential(idToken: idToken),
    );
    final user = userCredential.user!;
    await _profileSource.ensureProfileCreated(
      uid: user.uid,
      email: user.email ?? '',
      displayName: account.displayName,
      photoUrl: account.photoUrl,
    );
    return _requireProfile(user.uid);
  }

  @override
  Future<void> signOut() async {
    await firebaseAuth.signOut();
    // Đăng xuất luôn phiên Google (nếu có) để lần đăng nhập sau sạch sẽ.
    try {
      await googleSignIn.signOut();
    } catch (_) {
      // Không có phiên Google đang mở — bỏ qua.
    }
  }

  @override
  Future<UserProfile?> fetchProfile(String uid) => _profileSource.fetchProfile(uid);

  @override
  Stream<UserProfileSnapshot> observeProfile(String uid) => _profileSource.observeProfile(uid);

  Future<UserProfile> _requireProfile(String uid) async {
    final profile = await _profileSource.fetchProfile(uid);
    if (profile == null) {
      throw StateError('Không thể khởi tạo hồ sơ người dùng.');
    }
    return profile;
  }
}
