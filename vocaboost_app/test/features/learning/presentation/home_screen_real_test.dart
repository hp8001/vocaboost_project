import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/profile/presentation/widgets/user_avatar.dart';

import '../../../helpers/fake_progress_repository.dart';
import '../../../helpers/fake_vocabulary_repositories.dart';
import '../../../helpers/pump_home.dart';

WordProgress _progress(
  String wordId,
  String topicId, {
  DateTime? next,
  int total = 4,
  int correct = 2,
}) =>
    WordProgress(
      wordId: wordId,
      topicId: topicId,
      stability: 16,
      difficulty: 5,
      nextReviewDate: next ?? DateTime.utc(2026, 11, 20, 8, 0),
      lastReviewDate: DateTime.utc(2026, 11, 19, 8, 0),
      totalReviews: total,
      correctReviews: correct,
      state: 'review',
      lastRating: 3,
      pronunciationBestScore: 80,
      isWeak: false,
    );

Future<void> settle2(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

/// Fake progress repository mà fetchAll chờ mãi (chưa bao giờ hoàn tất) —
/// dùng để test trạng thái loading của Home.
class _PendingProgressRepository extends FakeProgressRepository {
  _PendingProgressRepository(this.gate);

  final Completer<List<WordProgress>> gate;

  @override
  Future<List<WordProgress>> fetchAll({required String uid}) => gate.future;
}

void main() {
  group('Home L02 — thanh trên & hồ sơ', () {
    testWidgets('chào theo từ cuối của displayName', (tester) async {
      await pumpHome(tester, profile: makeHomeProfile(displayName: 'Minh Nguyen'));
      expect(find.text('Xin chào, Nguyen'), findsOneWidget);
    });

    testWidgets('displayName rỗng → "bạn"', (tester) async {
      await pumpHome(tester, profile: makeHomeProfile(displayName: '   '));
      expect(find.text('Xin chào, bạn'), findsOneWidget);
    });

    testWidgets('chíp streak: lastStudyDate hôm qua → n ngày', (tester) async {
      await pumpHome(tester, profile: makeHomeProfile(currentStreak: 5));
      expect(find.text('5 ngày'), findsOneWidget);
    });

    testWidgets('chíp streak: cách ≥2 ngày → 0 ngày', (tester) async {
      await pumpHome(
        tester,
        profile: makeHomeProfile(
          currentStreak: 5,
          lastStudyDate: DateTime.utc(2026, 11, 17, 8, 0),
        ),
      );
      expect(find.text('0 ngày'), findsOneWidget);
    });

    testWidgets('chíp streak: chưa từng học → 0 ngày', (tester) async {
      await pumpHome(
        tester,
        profile: makeHomeProfile(currentStreak: 5, neverStudied: true),
      );
      expect(find.text('0 ngày'), findsOneWidget);
    });

    testWidgets('thẻ cấp: nhãn XP thường', (tester) async {
      await pumpHome(tester, profile: makeHomeProfile(totalXP: 380));
      expect(find.text('Cấp 3'), findsOneWidget);
      expect(find.text('380/500 XP'), findsOneWidget);
    });

    testWidgets('thẻ cấp: cấp tối đa', (tester) async {
      await pumpHome(tester, profile: makeHomeProfile(totalXP: 20000));
      expect(find.text('Cấp 15'), findsOneWidget);
      expect(find.text('20000 XP'), findsOneWidget);
    });
  });

  group('Home L02 — số từ đến hạn & gợi ý', () {
    testWidgets('số từ đến hạn: đếm từ active đến hạn, bỏ mồ côi', (tester) async {
      await pumpHome(
        tester,
        topics: FakeTopicRepository(
          topics: [makeTopic(id: 'family', totalWords: 3)],
        ),
        vocab: FakeVocabularyRepository(
          vocabularies: [
            makeVocabulary(id: 'w1', topicId: 'family'),
            makeVocabulary(id: 'w2', topicId: 'family'),
          ],
        ),
        progress: FakeProgressRepository(
          progressByWord: {
            'w1': _progress('w1', 'family'),
            'w2': _progress('w2', 'family', next: DateTime.utc(2026, 11, 21)),
            'ghost': _progress('ghost', 'family', next: DateTime.utc(2026, 11, 19)),
          },
        ),
      );
      expect(find.text('1'), findsOneWidget);
    });

    testWidgets('hai thẻ gợi ý + % hoàn thành (cùng số liệu lưới)',
        (tester) async {
      await pumpHome(
        tester,
        topics: FakeTopicRepository(
          topics: [
            makeTopic(id: 'family', totalWords: 10),
            makeTopic(id: 'travel', nameVi: 'Du lịch', totalWords: 10, order: 2),
          ],
        ),
        vocab: FakeVocabularyRepository(
          vocabularies: [
            makeVocabulary(id: 'w1', topicId: 'family'),
            makeVocabulary(id: 't1', topicId: 'travel', word: 'travel'),
          ],
        ),
        progress: FakeProgressRepository(
          progressByWord: {
            'w1': _progress('w1', 'family', total: 10, correct: 9),
            't1': _progress('t1', 'travel', total: 4, correct: 1),
          },
        ),
      );
      expect(find.text('Gia đình'), findsOneWidget);
      expect(find.text('Du lịch'), findsOneWidget);
      expect(find.text('10% hoàn thành'), findsNWidgets(2));
    });

    testWidgets('rỗng (chưa có lượt ôn) → dòng gợi ý, không thẻ', (tester) async {
      await pumpHome(tester);
      expect(find.byKey(const Key('homeSuggestionsEmpty')), findsOneWidget);
      expect(find.text('Học ngay'), findsNothing);
    });
  });

  group('Home L02 — loading / error / thử lại', () {
    testWidgets('loading: hiện spinner khi overview chưa xong', (tester) async {
      final gate = Completer<List<WordProgress>>();
      addTearDown(() => gate.complete(const []));
      await pumpHome(
        tester,
        progress: _PendingProgressRepository(gate),
        vocab: FakeVocabularyRepository(
          vocabularies: [makeVocabulary(id: 'w1', topicId: 'family')],
        ),
      );
      expect(find.byType(CircularProgressIndicator), findsWidgets);
    });

    testWidgets('error: hiện thông báo + Thử lại hoạt động', (tester) async {
      final progressRepo = FakeProgressRepository(errorToThrow: Exception('boom'));
      await pumpHome(
        tester,
        progress: progressRepo,
        vocab: FakeVocabularyRepository(
          vocabularies: [makeVocabulary(id: 'w1', topicId: 'family')],
        ),
      );
      expect(find.text('Không thể tải số từ đến hạn.'), findsOneWidget);
      expect(find.text('Không thể tải gợi ý chủ đề.'), findsOneWidget);
      expect(inTempTools('Trắc nghiệm'), findsOneWidget);

      progressRepo.errorToThrow = null;
      await tester.tap(find.text('Thử lại').first);
      await settle2(tester);
      await settle2(tester);
      expect(find.text('Không thể tải số từ đến hạn.'), findsNothing);
    });
  });

  group('Home L02 — điều hướng', () {
    testWidgets('tab Chủ đề → /topics', (tester) async {
      final r = homeRouter();
      await pumpHome(tester, router: r);
      await tester.tap(navTab('Chủ đề'));
      await settle2(tester);
      expect(r.state.matchedLocation, '/topics');
    });

    testWidgets('tab Ôn tập dùng push → /review; quay lại về Home', (tester) async {
      final r = homeRouter();
      await pumpHome(tester, router: r);
      await tester.tap(navTab('Ôn tập'));
      await settle2(tester);
      await settle2(tester);
      expect(r.state.matchedLocation, '/review');
      await tester.state<NavigatorState>(find.byType(Navigator)).maybePop();
      await tester.pumpAndSettle();
      expect(r.state.matchedLocation, '/home');
      // P8-3: Home chờ 400ms sau pop để write commit rồi invalidate — pump hết
      // timer để không còn pending timer khi test kết thúc.
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 50));
    });

    testWidgets('tab Xếp hạng → /leaderboard', (tester) async {
      final r = homeRouter();
      await pumpHome(tester, router: r);
      await tester.tap(navTab('Xếp hạng'));
      await settle2(tester);
      expect(r.state.matchedLocation, '/leaderboard');
    });

    testWidgets('tab Hồ sơ → /profile', (tester) async {
      final r = homeRouter();
      await pumpHome(tester, router: r);
      await tester.tap(navTab('Hồ sơ'));
      await tester.pumpAndSettle();
      expect(r.state.matchedLocation, '/profile');
    });

    testWidgets('nút avatar → /profile', (tester) async {
      final r = homeRouter();
      await pumpHome(tester, router: r);
      await tester.tap(find.byKey(const Key('homeAvatarButton')));
      await tester.pumpAndSettle();
      expect(r.state.matchedLocation, '/profile');
    });

    testWidgets('avatar hiện UserAvatar chữ cái đầu khi có hồ sơ', (tester) async {
      await pumpHome(tester, profile: makeHomeProfile(displayName: 'Minh'));
      expect(find.byType(UserAvatar), findsOneWidget);
      expect(find.text('M'), findsOneWidget);
    });

    testWidgets('hồ sơ chưa có → giữ icon người cũ nhưng bấm được tới /profile',
        (tester) async {
      final r = homeRouter();
      await pumpHome(tester, router: r, hideProfile: true);
      final button = find.byKey(const Key('homeAvatarButton'));
      expect(
        find.descendant(of: button, matching: find.byIcon(Icons.person)),
        findsOneWidget,
      );
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(r.state.matchedLocation, '/profile');
    });

    testWidgets('Bắt đầu ôn → push /review', (tester) async {
      final r = homeRouter();
      await pumpHome(tester, router: r);
      await tester.tap(find.text('Bắt đầu ôn'));
      await settle2(tester);
      expect(r.state.matchedLocation, '/review');
    });
  });

  group('Home L02 — Luyện tập', () {
    testWidgets('giữ đủ các lối vào cũ, không còn Huy hiệu/Thông báo thử',
        (tester) async {
      await pumpHome(tester);
      for (final label in [
        'Xem chủ đề',
        'Ôn tập',
        'Trắc nghiệm',
        'Điền từ',
        'Nghe và gõ',
        'Luyện phát âm',
        'Thống kê',
        'Từ yếu',
      ]) {
        expect(inTempTools(label), findsOneWidget);
      }
      expect(inTempTools('Huy hiệu'), findsNothing);
      expect(inTempTools('Thông báo thử'), findsNothing);
    });

    testWidgets('Trắc nghiệm vẫn vào /quiz/mc', (tester) async {
      final r = homeRouter();
      await pumpHome(tester, router: r);
      await tester.ensureVisible(inTempTools('Trắc nghiệm'));
      await tester.pumpAndSettle();
      await tester.tap(inTempTools('Trắc nghiệm'));
      await settle2(tester);
      expect(r.state.matchedLocation, '/quiz/mc');
    });

    testWidgets('đủ 8 nhãn trong khu tempToolsSection', (tester) async {
      await pumpHome(tester);
      for (final label in [
        'Xem chủ đề',
        'Ôn tập',
        'Trắc nghiệm',
        'Điền từ',
        'Nghe và gõ',
        'Luyện phát âm',
        'Thống kê',
        'Từ yếu',
      ]) {
        expect(inTempTools(label), findsOneWidget);
      }
    });

    testWidgets('hai ô đầu cùng hàng: cùng dy, khác dx', (tester) async {
      await pumpHome(tester);
      final a = tester.getTopLeft(find.byKey(const Key('toolTile_Xem chủ đề')));
      final b = tester.getTopLeft(find.byKey(const Key('toolTile_Ôn tập')));
      expect(a.dy, b.dy);
      expect(a.dx, isNot(b.dx));
    });

    testWidgets('textScale 1.3: hai ô cùng hàng có chiều cao bằng nhau',
        (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpHome(tester);
      final sizeA =
          tester.getSize(find.byKey(const Key('toolTile_Xem chủ đề')));
      final sizeB = tester.getSize(find.byKey(const Key('toolTile_Ôn tập')));
      expect(sizeA.height, sizeB.height);
      expect(tester.takeException(), isNull);
    });
  });

  group('Home L02 — không tràn', () {
    testWidgets('360×640 textScale 1.3: không exception kể cả tên dài', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await pumpHome(
        tester,
        profile: makeHomeProfile(displayName: 'Nguyen Van Rat Dai Ten Ho Ten'),
        topics: FakeTopicRepository(topics: [makeTopic(id: 'family', totalWords: 10)]),
        vocab: FakeVocabularyRepository(
          vocabularies: [makeVocabulary(id: 'w1', topicId: 'family')],
        ),
        progress: FakeProgressRepository(
          progressByWord: {'w1': _progress('w1', 'family')},
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}


