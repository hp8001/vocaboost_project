import 'package:flutter_test/flutter_test.dart';
import 'package:vocaboost_app/features/admin/domain/next_topic_order.dart';
import 'package:vocaboost_app/features/vocabulary/domain/topic.dart';

Topic _topic(int order) => Topic(
      id: 't$order',
      nameVi: 'Chủ đề $order',
      nameEn: 'Topic $order',
      icon: 'x',
      totalWords: 0,
      order: order,
      isActive: true,
    );

void main() {
  group('nextTopicOrder', () {
    test('danh sách rỗng → topicMinOrder (1)', () {
      expect(nextTopicOrder(const []), 1);
    });

    test('max(order) + 1', () {
      expect(nextTopicOrder([_topic(1), _topic(2), _topic(5)]), 6);
    });

    test('một phần tử', () {
      expect(nextTopicOrder([_topic(3)]), 4);
    });

    test('không phụ thuộc thứ tự mảng', () {
      expect(nextTopicOrder([_topic(10), _topic(1)]), 11);
    });
  });
}
