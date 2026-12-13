import 'package:flutter_test/flutter_test.dart';
import 'package:vocaboost_app/features/admin/domain/topic_form_validator.dart';

void main() {
  group('validateTopicForm — tạo mới', () {
    test('hợp lệ → không lỗi', () {
      expect(
        validateTopicForm(
          nameVi: 'Gia đình',
          nameEn: 'Family',
          orderInput: '2',
          isCreate: true,
        ),
        isEmpty,
      );
    });

    test('nameVi rỗng → lỗi nameVi', () {
      final e = validateTopicForm(
        nameVi: '  ',
        nameEn: 'Family',
        orderInput: '2',
        isCreate: true,
      );
      expect(e['nameVi'], isNotNull);
      expect(e.containsKey('nameEn'), isFalse);
    });

    test('nameEn rỗng → lỗi nameEn', () {
      final e = validateTopicForm(
        nameVi: 'Gia đình',
        nameEn: ' ',
        orderInput: '2',
        isCreate: true,
      );
      expect(e['nameEn'], isNotNull);
    });

    test('slug rỗng → lỗi riêng cho nameEn', () {
      final e = validateTopicForm(
        nameVi: 'Gia đình',
        nameEn: '!!!',
        orderInput: '2',
        isCreate: true,
      );
      expect(
        e['nameEn'],
        'Tên tiếng Anh cần có chữ cái hoặc số (a–z, 0–9).',
      );
    });

    test('thứ tự để trống → lỗi riêng', () {
      final e = validateTopicForm(
        nameVi: 'x',
        nameEn: 'Family',
        orderInput: ' ',
        isCreate: true,
      );
      expect(e['order'], 'Vui lòng nhập thứ tự hiển thị.');
    });

    test('thứ tự số thập phân → lỗi riêng "số nguyên"', () {
      final e = validateTopicForm(
        nameVi: 'x',
        nameEn: 'Family',
        orderInput: '1.5',
        isCreate: true,
      );
      expect(e['order'], 'Thứ tự phải là số nguyên.');
    });

    test('thứ tự không phải số (chữ) → lỗi riêng "số nguyên"', () {
      final e = validateTopicForm(
        nameVi: 'x',
        nameEn: 'Family',
        orderInput: 'abc',
        isCreate: true,
      );
      expect(e['order'], 'Thứ tự phải là số nguyên.');
    });

    test('thứ tự < 1 → lỗi riêng', () {
      final e0 = validateTopicForm(
        nameVi: 'x',
        nameEn: 'Family',
        orderInput: '0',
        isCreate: true,
      );
      expect(e0['order'], 'Thứ tự phải lớn hơn hoặc bằng 1.');
      final eNeg = validateTopicForm(
        nameVi: 'x',
        nameEn: 'Family',
        orderInput: '-1',
        isCreate: true,
      );
      expect(eNeg['order'], 'Thứ tự phải lớn hơn hoặc bằng 1.');
    });

    test('thứ tự hợp lệ → không lỗi order', () {
      final e = validateTopicForm(
        nameVi: 'x',
        nameEn: 'Family',
        orderInput: '1',
        isCreate: true,
      );
      expect(e['order'], isNull);
    });
  });

  group('validateTopicForm — sửa', () {
    test('nameEn không sinh được slug vẫn hợp lệ (id không đổi)', () {
      expect(
        validateTopicForm(
          nameVi: 'x',
          nameEn: '!!!',
          orderInput: '1',
          isCreate: false,
        ),
        isEmpty,
      );
    });

    test('nameEn rỗng vẫn là lỗi khi sửa', () {
      final e = validateTopicForm(
        nameVi: 'x',
        nameEn: '',
        orderInput: '1',
        isCreate: false,
      );
      expect(e['nameEn'], isNotNull);
    });

    test('order sai vẫn là lỗi khi sửa', () {
      final e = validateTopicForm(
        nameVi: 'x',
        nameEn: 'Family',
        orderInput: '0',
        isCreate: false,
      );
      expect(e['order'], isNotNull);
    });
  });
}
