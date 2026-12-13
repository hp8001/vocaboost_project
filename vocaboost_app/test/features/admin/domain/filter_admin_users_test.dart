import 'package:flutter_test/flutter_test.dart';
import 'package:vocaboost_app/features/admin/domain/admin_user_summary.dart';
import 'package:vocaboost_app/features/admin/domain/filter_admin_users.dart';

AdminUserSummary _u(String id, {String name = '', String email = ''}) =>
    AdminUserSummary(uid: id, displayName: name, email: email);

void main() {
  final users = [
    _u('1', name: 'Nguyễn An', email: 'an.nguyen@example.com'),
    _u('2', name: 'Trần Bình', email: 'binh.tran@example.com'),
    _u('3', name: '', email: 'le@example.com'),
  ];

  group('filterAdminUsers', () {
    test('query rỗng / chỉ khoảng trắng → tất cả', () {
      expect(filterAdminUsers(users, ''), hasLength(3));
      expect(filterAdminUsers(users, '   '), hasLength(3));
    });

    test('trim khoảng trắng đầu/cuối', () {
      expect(filterAdminUsers(users, '  Bì  '), hasLength(1));
    });

    test('không phân biệt hoa/thường', () {
      expect(filterAdminUsers(users, 'BÌ'), hasLength(1));
      expect(filterAdminUsers(users, 'bì'), hasLength(1));
    });

    test('"chứa" giữa chuỗi displayName', () {
      expect(filterAdminUsers(users, 'Bì'), hasLength(1));
    });

    test('so khớp email', () {
      expect(filterAdminUsers(users, 'tran@example'), hasLength(1));
    });

    test('displayName rỗng → khớp qua email', () {
      expect(filterAdminUsers(users, 'LE@EXAMPLE'), hasLength(1));
    });

    test('không khớp → rỗng', () {
      expect(filterAdminUsers(users, 'zzz'), isEmpty);
    });

    test('không bỏ dấu (chỉ khớp qua email)', () {
      final result = filterAdminUsers(users, 'Nguyen');
      expect(result, hasLength(1)); // khớp qua email 'an.nguyen@example.com'
      expect(result.single.uid, '1');
    });

    test('không đổi danh sách gốc', () {
      final before = users.length;
      filterAdminUsers(users, 'An');
      expect(users.length, before);
    });
  });
}
