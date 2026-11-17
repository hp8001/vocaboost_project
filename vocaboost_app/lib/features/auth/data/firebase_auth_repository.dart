import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/utils/date_utils.dart';
import '../../profile/domain/user_profile.dart';
import '../domain/auth_repository.dart';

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
  });

  final FirebaseAuth firebaseAuth;
  final FirebaseFirestore firestore;
  final GoogleSignIn googleSignIn;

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
    await _createProfileIfMissing(user, displayName: displayName);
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
    return _requireProfile(credential.user!.uid);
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
    await _createProfileIfMissing(
      user,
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
  Future<UserProfile?> fetchProfile(String uid) => _fetchProfile(uid);

  Future<void> _createProfileIfMissing(
    User user, {
    String? displayName,
    String? photoUrl,
  }) async {
    final docRef = firestore.collection('users').doc(user.uid);
    final snapshot = await docRef.get().timeout(
          const Duration(seconds: 20),
          onTimeout: () => throw StateError(
            'Không thể kết nối Firestore (20s) khi kiểm tra hồ sơ.',
          ),
        );
    if (snapshot.exists) return;

    final now = DateTime.now().toUtc();
    final rawName = (displayName ?? user.displayName ?? '').trim();
    final effectiveName = rawName.isEmpty ? 'Người dùng' : rawName;

    await docRef.set(<String, dynamic>{
      'uid': user.uid,
      'displayName': effectiveName,
      'email': user.email ?? '',
      'photoUrl': photoUrl,
      'role': 'learner',
      'level': 1,
      'totalXP': 0,
      'currentStreak': 0,
      'longestStreak': 0,
      'lastStudyDate': null,
      'weeklyXP': 0,
      'weeklyXPResetAt': nextMondayStartUtc(now),
      'totalWordsLearned': 0,
      'dailyGoal': 10,
      'isDisabled': false,
      'createdAt': now,
    }).timeout(
      const Duration(seconds: 20),
      onTimeout: () => throw StateError(
        'Không thể ghi hồ sơ lên Firestore (20s).',
      ),
    );
  }

  Future<UserProfile?> _fetchProfile(String uid) async {
    final doc = await firestore.collection('users').doc(uid).get().timeout(
          const Duration(seconds: 20),
          onTimeout: () => throw StateError(
            'Không thể kết nối Firestore (20s) khi đọc hồ sơ.',
          ),
        );
    if (!doc.exists) return null;
    final data = doc.data() as Map<String, dynamic>;
    final converted = <String, dynamic>{};
    for (final entry in data.entries) {
      converted[entry.key] = entry.value is Timestamp
          ? (entry.value as Timestamp).toDate()
          : entry.value;
    }
    return UserProfile.fromMap(converted);
  }

  Future<UserProfile> _requireProfile(String uid) async {
    final profile = await _fetchProfile(uid);
    if (profile == null) {
      throw StateError('Không thể khởi tạo hồ sơ người dùng.');
    }
    return profile;
  }
}
