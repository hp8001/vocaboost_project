import 'package:flutter_test/flutter_test.dart';
import 'package:vocaboost_app/core/constants/admin_constants.dart';
import 'package:vocaboost_app/features/admin/domain/slugify_topic_id.dart';

void main() {
  group('slugifyTopicId', () {
    test('chữ thường cơ bản', () {
      expect(slugifyTopicId('Family'), 'family');
    });

    test('giữ chữ số', () {
      expect(slugifyTopicId('A1 Level'), 'a1_level');
    });

    test('space & ký tự đặc biệt → "_"', () {
      expect(slugifyTopicId('Food & Drink'), 'food_drink');
    });

    test('ký tự tiếng Việt / có dấu → "_"', () {
      // 'Gia Đình' → lowercase 'gia đình' → space + 'đ' + 'ì' đều thành '_'
      // → gộp thành 'gia_nh'.
      expect(slugifyTopicId('Gia Đình'), 'gia_nh');
    });

    test('cắt "_" hai đầu', () {
      expect(slugifyTopicId('  Travel  '), 'travel');
      expect(slugifyTopicId('!!!Work!!!'), 'work');
    });

    test('rỗng hoặc chỉ ký tự đặc biệt → ""', () {
      expect(slugifyTopicId(''), '');
      expect(slugifyTopicId('!!! ???'), '');
    });

    test('cắt độ dài tối đa', () {
      final long = 'a' * (AdminConstants.topicSlugMaxLength + 20);
      final slug = slugifyTopicId(long);
      expect(slug.length, AdminConstants.topicSlugMaxLength);
      expect(slug, 'a' * AdminConstants.topicSlugMaxLength);
    });

    test('gộp "_" liên tiếp', () {
      expect(slugifyTopicId('a  b   c'), 'a_b_c');
    });
  });
}
