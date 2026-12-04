import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/pronunciation/domain/pronunciation_word_selector.dart';

import '../../../helpers/fake_vocabulary_repositories.dart';

WordProgress makeProgress(String wordId, {required double score}) => WordProgress(
      wordId: wordId,
      topicId: 'family',
      stability: 3.0,
      difficulty: 5.0,
      nextReviewDate: DateTime.utc(2026, 11, 18, 8, 0),
      lastReviewDate: DateTime.utc(2026, 11, 17, 8, 0),
      totalReviews: 3,
      correctReviews: 2,
      state: 'review',
      lastRating: 3,
      pronunciationBestScore: score,
      isWeak: false,
    );

void main() {
  group('selectPronunciationWords', () {
    test('bỏ bản ghi mồ côi (từ không nằm trong active)', () {
      final active = [makeVocabulary(id: 'w1', word: 'mother')];
      final progress = [
        makeProgress('w1', score: 80),
        makeProgress('ghost', score: 10), // không có vocab tương ứng
      ];

      final result = selectPronunciationWords(
        progress: progress,
        activeVocabularies: active,
        random: math.Random(1),
      );

      expect(result.map((v) => v.id), ['w1']);
    });

    test('bỏ từ không hoạt động (isActive=false)', () {
      final active = [
        makeVocabulary(id: 'w1', word: 'mother'),
        makeVocabulary(id: 'w2', word: 'father', isActive: false),
      ];
      final progress = [
        makeProgress('w1', score: 80),
        makeProgress('w2', score: 40),
      ];

      final result = selectPronunciationWords(
        progress: progress,
        activeVocabularies: active,
        random: math.Random(1),
      );

      expect(result.map((v) => v.id), ['w1']);
    });

    test('thứ tự tăng dần theo pronunciationBestScore', () {
      final active = [
        makeVocabulary(id: 'wa', word: 'apple'),
        makeVocabulary(id: 'wb', word: 'banana'),
        makeVocabulary(id: 'wc', word: 'cat'),
        makeVocabulary(id: 'wd', word: 'dog'),
      ];
      final progress = [
        makeProgress('wa', score: 80),
        makeProgress('wb', score: 50),
        makeProgress('wc', score: 90),
        makeProgress('wd', score: 60),
      ];

      final result = selectPronunciationWords(
        progress: progress,
        activeVocabularies: active,
        random: math.Random(42),
      );

      expect(result.map((v) => v.id).toList(), ['wb', 'wd', 'wa', 'wc']);
    });

    test('hòa điểm: xáo trong nhóm cùng điểm bằng Random cố định seed', () {
      final active = [
        makeVocabulary(id: 'wa', word: 'apple'),
        makeVocabulary(id: 'wb', word: 'banana'),
        makeVocabulary(id: 'wc', word: 'cat'),
        makeVocabulary(id: 'wd', word: 'dog'),
      ];
      final progress = [
        makeProgress('wa', score: 70),
        makeProgress('wb', score: 70),
        makeProgress('wc', score: 70),
        makeProgress('wd', score: 90),
      ];

      final a = selectPronunciationWords(
        progress: progress,
        activeVocabularies: active,
        random: math.Random(1234),
      );
      final b = selectPronunciationWords(
        progress: progress,
        activeVocabularies: active,
        random: math.Random(1234),
      );

      expect(a.map((v) => v.id).toList(), b.map((v) => v.id).toList());
      expect(a.map((v) => v.id).toSet(), {'wa', 'wb', 'wc', 'wd'});
      expect(a.last.id, 'wd'); // điểm 90 luôn đứng cuối
      expect(a.take(3).map((v) => v.id).toSet(), {'wa', 'wb', 'wc'});
    });

    test('cắt tối đa maxWords (mặc định wordsPerSession)', () {
      final active = [
        for (var i = 0; i < 12; i++)
          makeVocabulary(id: 'w$i', word: 'word$i'),
      ];
      final progress = [
        for (var i = 0; i < 12; i++) makeProgress('w$i', score: 50.0 + i),
      ];

      final result = selectPronunciationWords(
        progress: progress,
        activeVocabularies: active,
        random: math.Random(7),
      );

      expect(result.length, 10);
      expect(result.map((v) => v.id).toSet(), {
        for (var i = 0; i < 10; i++) 'w$i',
      });
    });

    test('loại cụm từ quá dài (> maxPhraseWords từ)', () {
      final active = [
        makeVocabulary(id: 'wa', word: 'ice cream'),
        makeVocabulary(id: 'wb', word: 'a cup of tea'),
        makeVocabulary(id: 'wc', word: 'house'),
      ];
      final progress = [
        makeProgress('wa', score: 80),
        makeProgress('wb', score: 80),
        makeProgress('wc', score: 80),
      ];

      final result = selectPronunciationWords(
        progress: progress,
        activeVocabularies: active,
        random: math.Random(1),
      );

      expect(result.map((v) => v.id).toSet(), {'wa', 'wc'});
    });

    test('không có từ đã học → rỗng', () {
      final active = [makeVocabulary(id: 'w1', word: 'mother')];
      final result = selectPronunciationWords(
        progress: const [],
        activeVocabularies: active,
        random: math.Random(1),
      );
      expect(result, isEmpty);
    });
  });
}
