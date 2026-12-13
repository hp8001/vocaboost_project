import 'package:flutter_test/flutter_test.dart';
import 'package:vocaboost_app/features/admin/domain/admin_user_summary.dart';

void main() {
  group('AdminUserSummary.fromMap (khoan dung)', () {
    test('đủ trường → parse đầy đủ, uid = doc id', () {
      final summary = AdminUserSummary.fromMap({
        'displayName': 'Nguyễn An',
        'email': 'an@example.com',
        'role': 'admin',
        'totalXP': 380,
        'currentStreak': 7,
        'lastStudyDate': DateTime.utc(2026, 11, 27, 17, 0),
        'isDisabled': true,
      }, uid: 'u123');
      expect(summary.uid, 'u123');
      expect(summary.displayName, 'Nguyễn An');
      expect(summary.email, 'an@example.com');
      expect(summary.role, 'admin');
      expect(summary.totalXP, 380);
      expect(summary.currentStreak, 7);
      expect(summary.lastStudyDate, DateTime.utc(2026, 11, 27, 17, 0));
      expect(summary.isDisabled, isTrue);
    });

    test('thiếu mọi trường → mặc định, không ném', () {
      final summary = AdminUserSummary.fromMap({}, uid: 'uX');
      expect(summary.uid, 'uX');
      expect(summary.displayName, '');
      expect(summary.email, '');
      expect(summary.role, 'learner');
      expect(summary.totalXP, 0);
      expect(summary.currentStreak, 0);
      expect(summary.lastStudyDate, isNull);
      expect(summary.isDisabled, isFalse);
    });

    test('sai kiểu → mặc định, không ném', () {
      final summary = AdminUserSummary.fromMap({
        'displayName': 123,
        'email': true,
        'role': 'superuser',
        'totalXP': 'abc',
        'currentStreak': null,
        'lastStudyDate': 'hôm qua',
        'isDisabled': 'yes',
      }, uid: 'uY');
      expect(summary.displayName, '');
      expect(summary.email, '');
      expect(summary.role, 'learner');
      expect(summary.totalXP, 0);
      expect(summary.currentStreak, 0);
      expect(summary.lastStudyDate, isNull);
      expect(summary.isDisabled, isFalse);
    });

    test('lastStudyDate không UTC → chuẩn hóa về UTC', () {
      final summary = AdminUserSummary.fromMap({
        'lastStudyDate': DateTime(2026, 11, 28, 9, 0),
      }, uid: 'u1');
      expect(summary.lastStudyDate, DateTime.utc(2026, 11, 28, 2, 0));
    });
  });

  group('AdminUserSummary.copyWith', () {
    test('chỉ đổi isDisabled, giữ nguyên phần còn lại', () {
      final base = AdminUserSummary.fromMap({
        'displayName': 'A',
        'email': 'a@e.com',
        'role': 'admin',
        'totalXP': 5,
        'currentStreak': 2,
        'lastStudyDate': DateTime.utc(2026, 1, 1),
      }, uid: 'u1');
      final updated = base.copyWith(isDisabled: true);
      expect(updated.isDisabled, isTrue);
      expect(updated.uid, 'u1');
      expect(updated.displayName, 'A');
      expect(updated.email, 'a@e.com');
      expect(updated.role, 'admin');
      expect(updated.totalXP, 5);
      expect(updated.currentStreak, 2);
      expect(updated.lastStudyDate, base.lastStudyDate);
    });
  });

  group('AdminUserSummary equality / hashCode', () {
    test('bằng nhau khi mọi field bằng nhau', () {
      final a = AdminUserSummary.fromMap({
        'displayName': 'A',
        'email': 'a@e.com',
        'role': 'learner',
        'totalXP': 1,
        'currentStreak': 3,
        'lastStudyDate': DateTime.utc(2026, 2, 2),
      }, uid: 'u1');
      final b = AdminUserSummary.fromMap({
        'displayName': 'A',
        'email': 'a@e.com',
        'role': 'learner',
        'totalXP': 1,
        'currentStreak': 3,
        'lastStudyDate': DateTime.utc(2026, 2, 2),
      }, uid: 'u1');
      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });

    test('khác isDisabled → khác nhau', () {
      final a = AdminUserSummary.fromMap({}, uid: 'u1');
      final b = a.copyWith(isDisabled: true);
      expect(a == b, isFalse);
    });
  });
}
