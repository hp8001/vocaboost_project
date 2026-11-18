import 'dart:async';

import 'package:vocaboost_app/features/auth/domain/auth_repository.dart';
import 'package:vocaboost_app/features/profile/domain/user_profile.dart';

/// Fake [AuthRepository] dùng cho widget test router — điều khiển được
/// stream uid và stream hồ sơ (broadcast, emit thủ công từng bước).
class FakeAuthRepository implements AuthRepository {
  // sync: true để emit ngay lập tức cho listener hiện có (tránh race timing
  // giữa lúc emit và lúc provider subscribe — làm test xác định).
  final _uidController = StreamController<String?>.broadcast(sync: true);
  final _profileController = StreamController<UserProfile?>.broadcast(sync: true);

  int signOutCalls = 0;

  @override
  Stream<String?> observeAuthState() => _uidController.stream;

  @override
  Stream<UserProfile?> observeProfile(String uid) => _profileController.stream;

  @override
  Future<UserProfile?> fetchProfile(String uid) async => null;

  void emitUid(String? uid) => _uidController.add(uid);

  void emitProfile(UserProfile? profile) => _profileController.add(profile);

  void emitProfileError(Object error) => _profileController.addError(error);

  @override
  Future<UserProfile> registerWithEmail({
    required String displayName,
    required String email,
    required String password,
  }) async =>
      throw UnimplementedError();

  @override
  Future<UserProfile> signInWithEmail({
    required String email,
    required String password,
  }) async =>
      throw UnimplementedError();

  @override
  Future<UserProfile> signInWithGoogle() async => throw UnimplementedError();

  @override
  Future<void> signOut() async {
    signOutCalls++;
  }
}
