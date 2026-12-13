import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:vocaboost_app/features/admin/presentation/providers/admin_providers.dart';
import 'package:vocaboost_app/features/admin/presentation/providers/admin_topic_providers.dart';
import 'package:vocaboost_app/features/admin/presentation/screens/admin_topics_screen.dart';
import 'package:vocaboost_app/features/vocabulary/domain/topic.dart';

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
      icon: '👨‍👩‍👧‍👦',
      totalWords: 0,
      order: order,
      isActive: isActive,
    );

GoRouter topicsRouter() => GoRouter(
      initialLocation: '/admin/topics',
      routes: [
        GoRoute(
          path: '/admin/topics',
          builder: (_, _) => const AdminTopicsScreen(),
        ),
        GoRoute(
          path: '/admin/topics/create',
          builder: (_, _) => const Scaffold(
            body: Center(child: Text('CREATE_MARKER')),
          ),
        ),
        GoRoute(
          path: '/admin/topics/edit/:topicId',
          builder: (_, _) =>
              const Scaffold(body: Center(child: Text('EDIT_MARKER'))),
        ),
        GoRoute(
          path: '/admin',
          builder: (_, _) => const Scaffold(
            body: Center(child: Text('ADMIN_MARKER')),
          ),
        ),
      ],
    );

Future<void> pumpTopics(
  WidgetTester tester, {
  FakeAdminTopicRepository? repo,
  GoRouter? router,
}) async {
  final r = router ?? topicsRouter();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        adminTopicRepositoryProvider.overrideWithValue(
          repo ?? FakeAdminTopicRepository(),
        ),
      ],
      child: MaterialApp.router(routerConfig: r),
    ),
  );
  await tester.pump();
  await tester.pump();
}

Future<void> settleSnackBar(WidgetTester tester) async {
  await tester.pumpAndSettle(const Duration(seconds: 5));
}

void main() {
  group('AdminTopicsScreen — trạng thái', () {
    testWidgets('loading → vòng quay tải rồi hiện danh sách', (tester) async {
      final gate = Completer<void>();
      final repo = FakeAdminTopicRepository(topics: [_topic()])
        ..fetchGate = gate;
      await pumpTopics(tester, repo: repo);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('Gia đình'), findsOneWidget);
    });

    testWidgets('empty → "Chưa có chủ đề."', (tester) async {
      await pumpTopics(tester);
      await tester.pumpAndSettle();
      expect(find.text('Chưa có chủ đề.'), findsOneWidget);
    });

    testWidgets('error → thông báo + Thử lại hoạt động', (tester) async {
      final repo = FakeAdminTopicRepository()..errorToThrow = Exception('boom');
      await pumpTopics(tester, repo: repo);
      await tester.pumpAndSettle();
      expect(find.text('Không thể tải danh sách chủ đề.'), findsOneWidget);

      repo.errorToThrow = null;
      repo.topics.add(_topic());
      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();
      expect(find.text('Gia đình'), findsOneWidget);
    });

    testWidgets('hiện emoji / tên / phụ đề / Switch', (tester) async {
      final repo = FakeAdminTopicRepository(topics: [
        _topic(id: 'family', nameVi: 'Gia đình', nameEn: 'Family', order: 1),
        _topic(id: 'travel', nameVi: 'Du lịch', nameEn: 'Travel', order: 2),
      ]);
      await pumpTopics(tester, repo: repo);
      await tester.pumpAndSettle();

      expect(find.text('Gia đình'), findsOneWidget);
      expect(find.text('Family · thứ tự 1'), findsOneWidget);
      expect(find.text('Du lịch'), findsOneWidget);
      expect(find.text('Travel · thứ tự 2'), findsOneWidget);
      expect(find.text('👨‍👩‍👧‍👦'), findsNWidgets(2));
      expect(find.byType(Switch), findsNWidgets(2));
    });
  });

  group('AdminTopicsScreen — Switch ẩn/hiện', () {
    testWidgets('bật/tắt thành công → gọi setActive + SnackBar + cập nhật',
        (tester) async {
      final repo = FakeAdminTopicRepository(topics: [_topic(isActive: true)]);
      await pumpTopics(tester, repo: repo);
      await tester.pumpAndSettle();

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      expect(repo.setActiveCalls, 1);
      expect(repo.setActiveLog, [('family', false)]);
      expect(find.text('Đã ẩn chủ đề khỏi học viên.'), findsOneWidget);
      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
      await settleSnackBar(tester);
    });

    testWidgets('lỗi ghi → SnackBar lỗi + Switch về giá trị cũ', (tester) async {
      final repo = FakeAdminTopicRepository(topics: [_topic(isActive: true)])
        ..setActiveErrorToThrow = Exception('boom');
      await pumpTopics(tester, repo: repo);
      await tester.pumpAndSettle();

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      expect(find.text('Không thể cập nhật. Vui lòng thử lại.'), findsOneWidget);
      expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
      await settleSnackBar(tester);
    });

    testWidgets('hết giờ ghi → SnackBar cảnh báo + Switch về giá trị cũ',
        (tester) async {
      final repo = FakeAdminTopicRepository(topics: [_topic(isActive: true)])
        ..setActiveGate = Completer<void>();
      await pumpTopics(tester, repo: repo);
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
  });

  group('AdminTopicsScreen — điều hướng & overflow', () {
    testWidgets('bấm dòng → /admin/topics/edit/:id', (tester) async {
      final router = topicsRouter();
      final repo = FakeAdminTopicRepository(topics: [_topic()]);
      await pumpTopics(tester, repo: repo, router: router);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Gia đình'));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/admin/topics/edit/family');
      expect(find.text('EDIT_MARKER'), findsOneWidget);
    });

    testWidgets('FAB (+) → /admin/topics/create', (tester) async {
      final router = topicsRouter();
      await pumpTopics(tester, router: router);
      await tester.pumpAndSettle();

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/admin/topics/create');
      expect(find.text('CREATE_MARKER'), findsOneWidget);
    });

    testWidgets('không tràn ở 360×640, chữ 1.3x', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final repo = FakeAdminTopicRepository(topics: [
        _topic(id: 'family', nameVi: 'Gia đình', nameEn: 'Family', order: 1),
        _topic(
          id: 'food_drink',
          nameVi: 'Đồ ăn & thức uống',
          nameEn: 'Food & Drink',
          order: 2,
        ),
      ]);
      await pumpTopics(tester, repo: repo);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('adminTopicsProvider — setActive revert đúng phần tử', () {
    test('thành công giữ giá trị mới; lỗi chỉ hoàn lại phần tử đó', () async {
      final repo = FakeAdminTopicRepository(topics: [
        _topic(id: 'a', isActive: true),
        _topic(id: 'b', isActive: true),
      ]);
      final container = ProviderContainer(
        overrides: [adminTopicRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      final sub = container.listen(adminTopicsProvider, (_, _) {});
      await container.read(adminTopicsProvider.future);
      expect(repo.fetchCalls, 1);

      repo.setActiveErrorToThrow = Exception('boom');
      final result = await container
          .read(adminTopicsProvider.notifier)
          .setActive(topicId: 'a', active: false);
      expect(result, AdminToggleResult.error);

      final topics = container.read(adminTopicsProvider).value!;
      expect(topics.firstWhere((t) => t.id == 'a').isActive, isTrue);
      expect(topics.firstWhere((t) => t.id == 'b').isActive, isTrue);
      sub.close();
    });
  });
}


