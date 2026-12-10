import '../../learning/domain/word_progress.dart';
import '../../vocabulary/domain/vocabulary.dart';

/// Cách sắp xếp danh sách từ yếu trên màn L17 (route /weak).
///
/// Bốn chip ở hàng trên màn là các KIỂU SẮP XẾP chọn một (không phải bộ lọc):
/// danh sách luôn gồm MỌI từ yếu, chỉ đổi thứ tự hiển thị.
enum WeakWordSort { all, weakLowToHigh, weakHighToLow, dueSoonest }

extension WeakWordSortX on WeakWordSort {
  String get label => switch (this) {
        WeakWordSort.all => 'Tất cả',
        WeakWordSort.weakLowToHigh => 'Mức yếu: thấp → cao',
        WeakWordSort.weakHighToLow => 'Mức yếu: cao → thấp',
        WeakWordSort.dueSoonest => 'Hạn ôn gần nhất',
      };
}

/// Cặp (từ, tiến độ) trong danh sách từ yếu — thuần Dart, không import
/// Flutter/Firebase.
class WeakWordItem {
  const WeakWordItem({required this.vocabulary, required this.progress});

  final Vocabulary vocabulary;
  final WordProgress progress;
}

/// Sắp xếp danh sách từ yếu theo [WeakWordSort].
abstract final class WeakWordSorter {
  WeakWordSorter._();

  static List<WeakWordItem> sort(List<WeakWordItem> items, WeakWordSort sort) {
    final result = [...items];
    switch (sort) {
      case WeakWordSort.all:
        result.sort((a, b) => _compareWordThenId(a, b));
      case WeakWordSort.weakLowToHigh:
        result.sort((a, b) {
          final c = a.progress.difficulty.compareTo(b.progress.difficulty);
          return c != 0 ? c : _compareWordThenId(a, b);
        });
      case WeakWordSort.weakHighToLow:
        result.sort((a, b) {
          final c = b.progress.difficulty.compareTo(a.progress.difficulty);
          return c != 0 ? c : _compareWordThenId(a, b);
        });
      case WeakWordSort.dueSoonest:
        result.sort((a, b) {
          final c = a.progress.nextReviewDate.compareTo(b.progress.nextReviewDate);
          return c != 0 ? c : _compareWordThenId(a, b);
        });
    }
    return result;
  }

  /// Hòa luôn phân giải theo từ (không phân biệt hoa thường) rồi theo wordId
  /// để kết quả ổn định ở MỌI kiểu sắp xếp.
  static int _compareWordThenId(WeakWordItem a, WeakWordItem b) {
    final c = a.vocabulary.word.toLowerCase().compareTo(
          b.vocabulary.word.toLowerCase(),
        );
    return c != 0 ? c : a.vocabulary.id.compareTo(b.vocabulary.id);
  }
}
