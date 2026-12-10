import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/statistics/domain/weak_words.dart';
import 'package:vocaboost_app/features/vocabulary/domain/vocabulary.dart';

Vocabulary _vocab(String id, String word, {String topicId = 'family'}) =>
    Vocabulary(
      id: id,
      word: word,
      meaning: 'nghĩa $word',
      ipa: '/ipa/',
      exampleEn: 'example',
      exampleVi: 'ví dụ',
      topicId: topicId,
      partOfSpeech: 'n',
      cefrLevel: 'A1',
      isActive: true,
    );

WordProgress _progress(
  String wordId, {
  double difficulty = 8.0,
  DateTime? nextReviewDate,
}) =>
    WordProgress(
      wordId: wordId,
      topicId: 'family',
      stability: 3,
      difficulty: difficulty,
      nextReviewDate: nextReviewDate ?? DateTime.utc(2026, 12, 10),
      lastReviewDate: DateTime.utc(2026, 11, 20),
      totalReviews: 4,
      correctReviews: 1,
      state: 'review',
      lastRating: 1,
      pronunciationBestScore: 0,
      isWeak: true,
    );

WeakWordItem _item(
  String id,
  String word, {
  double difficulty = 8.0,
  DateTime? nextReviewDate,
}) =>
    WeakWordItem(
      vocabulary: _vocab(id, word),
      progress: _progress(id, difficulty: difficulty, nextReviewDate: nextReviewDate),
    );

void main() {
  group('WeakWordSorter', () {
    test('all: sắp A–Z theo từ không phân biệt hoa thường', () {
      final items = [
        _item('w3', 'banana'),
        _item('w1', 'Apple'),
        _item('w2', 'cherry'),
      ];
      final sorted = WeakWordSorter.sort(items, WeakWordSort.all);
      expect(sorted.map((e) => e.vocabulary.id), ['w1', 'w3', 'w2']);
    });

    test('weakLowToHigh: difficulty tăng dần (hòa theo từ)', () {
      final items = [
        _item('w1', 'mother', difficulty: 9.2),
        _item('w2', 'apple', difficulty: 7.5),
        _item('w3', 'zebra', difficulty: 8.0),
      ];
      final sorted = WeakWordSorter.sort(items, WeakWordSort.weakLowToHigh);
      expect(sorted.map((e) => e.vocabulary.id), ['w2', 'w3', 'w1']);
    });

    test('weakHighToLow: difficulty giảm dần', () {
      final items = [
        _item('w1', 'mother', difficulty: 7.5),
        _item('w2', 'apple', difficulty: 9.2),
        _item('w3', 'zebra', difficulty: 8.0),
      ];
      final sorted = WeakWordSorter.sort(items, WeakWordSort.weakHighToLow);
      expect(sorted.map((e) => e.vocabulary.id), ['w2', 'w3', 'w1']);
    });

    test('dueSoonest: nextReviewDate tăng dần, quá hạn lên đầu', () {
      final items = [
        _item('w1', 'mother', nextReviewDate: DateTime.utc(2026, 12, 20)),
        _item('w2', 'apple', nextReviewDate: DateTime.utc(2026, 12, 1)),
        _item('w3', 'zebra', nextReviewDate: DateTime.utc(2026, 11, 30)),
      ];
      final sorted = WeakWordSorter.sort(items, WeakWordSort.dueSoonest);
      expect(sorted.map((e) => e.vocabulary.id), ['w3', 'w2', 'w1']);
    });

    test('hòa: cùng mức/từ → theo wordId ổn định', () {
      final items = [
        _item('w2', 'apple', difficulty: 8.0),
        _item('w1', 'apple', difficulty: 8.0),
        _item('w3', 'apple', difficulty: 8.0),
      ];
      final sorted = WeakWordSorter.sort(items, WeakWordSort.weakLowToHigh);
      expect(sorted.map((e) => e.vocabulary.id), ['w1', 'w2', 'w3']);
    });

    test('chữ hoa/thường: Apple đứng trước banana (case-insensitive)', () {
      final items = [
        _item('w2', 'banana'),
        _item('w1', 'Apple'),
      ];
      final sorted = WeakWordSorter.sort(items, WeakWordSort.all);
      expect(sorted.map((e) => e.vocabulary.id), ['w1', 'w2']);
    });
  });
}
