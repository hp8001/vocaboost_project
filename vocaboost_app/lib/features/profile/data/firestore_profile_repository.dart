import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/profile_repository.dart';

/// Cài đặt [ProfileRepository] trên Cloud Firestore.
///
/// Mỗi hàm chỉ `update()` ĐÚNG MỘT trường (displayName / dailyGoal) để qua
/// firestore.rules (users/{uid}: chủ tài khoản active được update trừ
/// role/isDisabled/weeklyXP/weeklyXPResetAt). KHÔNG dùng set/merge — nếu hồ sơ
/// không tồn tại, Firestore ném lỗi not-found một cách tự nhiên (không tạo doc
/// mới). KHÔNG gọi get() trước update() (offline get() có thể treo/lỗi).
class FirestoreProfileRepository implements ProfileRepository {
  FirestoreProfileRepository({required this.firestore});

  final FirebaseFirestore firestore;

  @override
  Future<void> updateDisplayName(String uid, String name) {
    return firestore.collection('users').doc(uid).update({'displayName': name});
  }

  @override
  Future<void> updateDailyGoal(String uid, int goal) {
    return firestore.collection('users').doc(uid).update({'dailyGoal': goal});
  }
}
