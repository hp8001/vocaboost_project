import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:vocaboost_app/features/admin/domain/admin_topic_repository.dart';
import 'package:vocaboost_app/features/admin/presentation/providers/admin_topic_providers.dart';
import 'package:vocaboost_app/features/admin/presentation/providers/admin_vocab_providers.dart';
import 'package:vocaboost_app/features/admin/presentation/screens/admin_vocab_screen.dart';
import 'package:vocaboost_app/features/vocabulary/domain/topic.dart';
import 'package:vocaboost_app/features/vocabulary/domain/vocabulary.dart';

import '../../../helpers/fake_admin_repositories.dart';

Topic _topic({
  String id = 'family',
  String nameVi = 'Gia đình',
  String nameEn = 'Family',
  int order = 1,
  bool isActive = true,
}) =>
    Topic(
      id: id,
      nameVi: nameVi,
      nameEn: nameEn,
      icon: 'x',
      totalWords: 0,
      order: order,
      isActive: isActive,
    );

Vocabulary _word({
  String id = 'w1',
  String word = 'mother',
  String topicId = 'family',
  bool isActive = true,
}) =>
    Vocabulary(
      id: id,
      word: word,
      meaning: 'mẹ',
      ipa: '/ˈmʌðər/',
      exampleEn: 'My mother cooks dinner.',
      exampleVi: 'Mẹ tôi nấu bữa tối.',
      topicId: topicId,
      partOfSpeech: 'n',
      cefrLevel: 'A1',
      isActive: isActive,
    );

GoRouter vocabRouter() => GoRouter(
      initialLocation: '/admin/vocab',
      routes: [
        GoRoute(
          path: '/admin/vocab',
          builder: (_, _) => const AdminVocabScreen(),
        ),
        GoRoute(
          path: '/admin/vocab/create/:topicId',
          builder: (_, _) => const Scaffold(
            body: Center(child: Text('CREATE_MARKER')),
          ),
        ),
        GoRoute(
          path: '/admin/vocab/edit/:wordId',
          builder: (_, _) => const Scaffold(
            body: Center(child: Text('EDIT_MARKER')),
          ),
        ),
        GoRoute(
          path: '/admin',
          builder: (_, _) => const Scaffold(
            body: Center(child: Text('ADMIN_MARKER')),
          ),
        ),
      ],
    );

Future<void> pumpVocab(
  WidgetTester tester, {
  FakeAdminVocabRepository? repo,
  List<Topic>? topics,
  GoRouter? router,
  bool settle = true,
}) async {
  final topicList = repo?.topics ?? topics ?? [];
  final vocabRepo = repo ?? FakeAdminVocabRepository(topics: topicList);
  final r = router ?? vocabRouter();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        adminTopicRepositoryProvider.overrideWithValue(
          FakeAdminTopicRepository(topics: topicList),
        ),
        adminVocabRepositoryProvider.overrideWithValue(vocabRepo),
      ],
      child: MaterialApp.router(routerConfig: r),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump();
  }
}

Future<void> settleSnackBar(WidgetTester tester) async {
  await tester.pumpAndSettle(const Duration(seconds: 5));
}

void main() {
  group('AdminVocabScreen — trạng thái & lọc', () {
    testWidgets('mặc định chọn chủ đề đầu tiên theo order', (tester) async {
      final repo = FakeAdminVocabRepository(
        topics: [
          _topic(id: 'family', order: 1),
          _topic(id: 'travel', nameVi: 'Du lịch', nameEn: 'Travel', order: 2),
        ],
        vocabularies: [_word(id: 'w1', topicId: 'family')],
      );
      await pumpVocab(tester, repo: repo);
      await tester.pumpAndSettle();

      expect(find.text('Chủ đề: Gia đình'), findsOneWidget);
      expect(find.text('mother'), findsOneWidget);
      expect(find.text('mother'), findsOneWidget);
    });

    testWidgets('chưa có chủ đề → thông báo + ẩn FAB', (tester) async {
      await pumpVocab(tester);
      await tester.pumpAndSettle();
      expect(find.text('Chưa có chủ đề. Hãy tạo chủ đề trước.'), findsOneWidget);
      expect(find.byType(FloatingActionButton), findsNothing);
    });

    testWidgets('loading → vòng quay tải rồi hiện danh sách', (tester) async {
      final gate = Completer<void>();
      final repo = FakeAdminVocabRepository(
        topics: [_topic()],
        vocabularies: [_word()],
      )..fetchGate = gate;
      await pumpVocab(tester, repo: repo, settle: false);
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('mother'), findsOneWidget);
    });

    testWidgets('error → thông báo + Thử lại hoạt động', (tester) async {
      final repo = FakeAdminVocabRepository(topics: [_topic()])
        ..errorToThrow = Exception('boom');
      await pumpVocab(tester, repo: repo);
      await tester.pumpAndSettle();
      expect(find.text('Không thể tải danh sách từ vựng.'), findsOneWidget);

      repo.errorToThrow = null;
      repo.vocabularies.add(_word());
      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();
      expect(find.text('mother'), findsOneWidget);
    });

    testWidgets('chủ đề chưa có từ → empty', (tester) async {
      final repo = FakeAdminVocabRepository(topics: [_topic()]);
      await pumpVocab(tester, repo: repo);
      await tester.pumpAndSettle();
      expect(find.text('Chủ đề này chưa có từ vựng.'), findsOneWidget);
    });

    testWidgets('hiện word / {ipa} · {meaning} / Switch', (tester) async {
      final repo = FakeAdminVocabRepository(
        topics: [_topic()],
        vocabularies: [_word()],
      );
      await pumpVocab(tester, repo: repo);
      await tester.pumpAndSettle();

      expect(find.text('mother'), findsOneWidget);
      expect(find.text('/ˈmʌðər/ · mẹ'), findsOneWidget);
      expect(find.byType(Switch), findsOneWidget);
    });

    testWidgets('sắp xếp theo word ở client', (tester) async {
      final repo = FakeAdminVocabRepository(
        topics: [_topic()],
        vocabularies: [
          _word(id: 'w1', word: 'zebra'),
          _word(id: 'w2', word: 'apple'),
        ],
      );
      await pumpVocab(tester, repo: repo);
      await tester.pumpAndSettle();

      final words = tester.widgetList<Text>(find.byType(Text)).map((t) => t.data).toList();
      expect(words.indexOf('apple'), lessThan(words.indexOf('zebra')));
    });

    testWidgets('bottom sheet liệt kê mọi chủ đề theo order kèm (ẩn)',
        (tester) async {
      final repo = FakeAdminVocabRepository(
        topics: [
          _topic(id: 'family', order: 1, isActive: true),
          _topic(
            id: 'travel',
            nameVi: 'Du lịch',
            nameEn: 'Travel',
            order: 2,
            isActive: false,
          ),
        ],
      );
      await pumpVocab(tester, repo: repo);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Chủ đề: Gia đình'));
      await tester.pumpAndSettle();
      expect(find.text('Du lịch'), findsOneWidget);
      expect(find.text('Travel (ẩn)'), findsOneWidget);

      // Chọn chủ đề ẩn → chip đổi + đọc lại danh sách theo topic mới.
      await tester.tap(find.text('Du lịch'));
      await tester.pumpAndSettle();
      expect(find.text('Chủ đề: Du lịch'), findsOneWidget);
      expect(repo.fetchByTopicCalls, greaterThanOrEqualTo(2));
    });
  });

  group('AdminVocabScreen — Switch ẩn/hiện', () {
    testWidgets('bật/tắt thành công → gọi setActive + SnackBar + cập nhật',
        (tester) async {
      final repo = FakeAdminVocabRepository(
        topics: [_topic()],
        vocabularies: [_word(isActive: true)],
      );
      await pumpVocab(tester, repo: repo);
      await tester.pumpAndSettle();

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      expect(repo.setActiveCalls, 1);
      expect(repo.setActiveLog, [('w1', false)]);
      expect(find.text('Đã ẩn từ khỏi học viên.'), findsOneWidget);
      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
      await settleSnackBar(tester);
    });

    testWidgets('lỗi ghi → SnackBar lỗi + Switch về giá trị cũ', (tester) async {
      final repo = FakeAdminVocabRepository(
        topics: [_topic()],
        vocabularies: [_word(isActive: true)],
      )..setActiveErrorToThrow = Exception('boom');
      await pumpVocab(tester, repo: repo);
      await tester.pumpAndSettle();

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      expect(find.text('Không thể cập nhật. Vui lòng thử lại.'), findsOneWidget);
      expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
      await settleSnackBar(tester);
    });

    testWidgets('hết giờ ghi → SnackBar cảnh báo + Switch về giá trị cũ',
        (tester) async {
      final repo = FakeAdminVocabRepository(
        topics: [_topic()],
        vocabularies: [_word(isActive: true)],
      )..setActiveGate = Completer<void>();
      await pumpVocab(tester, repo: repo);
      await tester.pumpAndSettle();

      await tester.tap(find.byType(Switch));
      await tester.pump();
      await tester.pump(const Duration(seconds: 8));
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        find.text('Chưa nhận được xác nhận từ máy chủ. '
            'Hãy kiểm tra kết nối rồi tải lại danh sách.'),
        findsOneWidget,
      );
      expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
      await settleSnackBar(tester);
    });

    testWidgets('TopicNotFoundException → "Chủ đề không tồn tại." + invalidate',
        (tester) async {
      final repo = FakeAdminVocabRepository(
        topics: [_topic()],
        vocabularies: [_word(isActive: true)],
      )..setActiveErrorToThrow = TopicNotFoundException('family');
      await pumpVocab(tester, repo: repo);
      await tester.pumpAndSettle();
      final callsBefore = repo.fetchByTopicCalls;

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      expect(find.text('Chủ đề không tồn tại.'), findsOneWidget);
      expect(repo.fetchByTopicCalls, greaterThan(callsBefore));
      await settleSnackBar(tester);
    });
  });

  group('AdminVocabScreen — điều hướng & overflow', () {
    testWidgets('bấm dòng → /admin/vocab/edit/:wordId', (tester) async {
      final router = vocabRouter();
      final repo = FakeAdminVocabRepository(
        topics: [_topic()],
        vocabularies: [_word()],
      );
      await pumpVocab(tester, repo: repo, router: router);
      await tester.pumpAndSettle();

      await tester.tap(find.text('mother'));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/admin/vocab/edit/w1');
      expect(find.text('EDIT_MARKER'), findsOneWidget);
    });

    testWidgets('FAB (+) → /admin/vocab/create/{topicId đang lọc',
        (tester) async {
      final router = vocabRouter();
      final repo = FakeAdminVocabRepository(topics: [_topic()]);
      await pumpVocab(tester, repo: repo, router: router);
      await tester.pumpAndSettle();

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/admin/vocab/create/family');
      expect(find.text('CREATE_MARKER'), findsOneWidget);
    });

    testWidgets('không tràn ở 360×640, chữ 1.3x', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final repo = FakeAdminVocabRepository(
        topics: [
          _topic(id: 'food_drink', nameVi: 'Đồ ăn & thức uống', nameEn: 'Food & Drink'),
        ],
        vocabularies: [_word(word: 'supercalifragilistic')],
      );
      await pumpVocab(tester, repo: repo);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}


