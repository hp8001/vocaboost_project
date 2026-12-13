import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:vocaboost_app/features/admin/domain/admin_topic_repository.dart';
import 'package:vocaboost_app/features/admin/presentation/providers/admin_topic_providers.dart';
import 'package:vocaboost_app/features/admin/presentation/screens/admin_topic_form_screen.dart';
import 'package:vocaboost_app/features/admin/presentation/screens/admin_topics_screen.dart';
import 'package:vocaboost_app/features/vocabulary/domain/topic.dart';

import '../../../helpers/fake_admin_repositories.dart';

Topic _topic({
  String id = 'family',
  String nameVi = 'Gia đình',
  String nameEn = 'Family',
  int order = 1,
  bool isActive = true,
  int totalWords = 5,
}) =>
    Topic(
      id: id,
      nameVi: nameVi,
      nameEn: nameEn,
      icon: '👨‍👩‍👧‍👦',
      totalWords: totalWords,
      order: order,
      isActive: isActive,
    );

GoRouter formRouter() => GoRouter(
      initialLocation: '/admin/topics',
      routes: [
        GoRoute(
          path: '/admin/topics',
          builder: (_, _) => const AdminTopicsScreen(),
        ),
        GoRoute(
          path: '/admin/topics/create',
          builder: (_, _) => const AdminTopicFormScreen(),
        ),
        GoRoute(
          path: '/admin/topics/edit/:topicId',
          builder: (context, state) => AdminTopicFormScreen(
            topicId: state.pathParameters['topicId']!,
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

Future<void> pumpForm(
  WidgetTester tester, {
  required FakeAdminTopicRepository repo,
  GoRouter? router,
}) async {
  final r = router ?? formRouter();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        adminTopicRepositoryProvider.overrideWithValue(repo),
      ],
      child: MaterialApp.router(routerConfig: r),
    ),
  );
  await tester.pump();
  await tester.pump();
}

Future<void> openCreate(WidgetTester tester, GoRouter router) async {
  unawaited(router.push('/admin/topics/create'));
  await tester.pumpAndSettle();
}

Future<void> openEdit(
  WidgetTester tester,
  GoRouter router,
  String id,
) async {
  unawaited(router.push('/admin/topics/edit/$id'));
  await tester.pumpAndSettle();
}

String fieldText(WidgetTester tester, int index) =>
    tester.widget<TextField>(find.byType(TextField).at(index)).controller!.text;

Future<void> fillForm(
  WidgetTester tester, {
  String nameVi = 'Gia đình',
  String nameEn = 'Family',
  String order = '1',
}) async {
  await tester.enterText(find.byType(TextField).at(0), nameVi);
  await tester.enterText(find.byType(TextField).at(1), nameEn);
  await tester.enterText(find.byType(TextField).at(2), order);
}

Future<void> save(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Lưu'));
  await tester.tap(find.text('Lưu'));
  await tester.pumpAndSettle();
}

Future<void> settleSnackBar(WidgetTester tester) async {
  await tester.pumpAndSettle(const Duration(seconds: 5));
}

bool switchValue(WidgetTester tester) =>
    tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value;

void main() {
  group('AdminTopicFormScreen — tạo mới', () {
    testWidgets('mặc định: order gợi ý, Switch TẮT, helper slug', (tester) async {
      final repo = FakeAdminTopicRepository();
      final router = formRouter();
      await pumpForm(tester, repo: repo, router: router);
      await tester.pumpAndSettle();
      await openCreate(tester, router);

      expect(fieldText(tester, 2), '1'); // danh sách rỗng → topicMinOrder
      expect(switchValue(tester), isFalse);
      expect(find.text('Mã chủ đề tự sinh từ tên này.'), findsOneWidget);
    });

    testWidgets('order gợi ý = max(order)+1 khi danh sách đã tải',
        (tester) async {
      final repo = FakeAdminTopicRepository(topics: [
        _topic(id: 'a', order: 1),
        _topic(id: 'b', order: 2),
      ]);
      final router = formRouter();
      await pumpForm(tester, repo: repo, router: router);
      await tester.pumpAndSettle();
      await openCreate(tester, router);

      expect(fieldText(tester, 2), '3');
    });

    testWidgets('validate: để trống → lỗi theo trường, không gọi create',
        (tester) async {
      final repo = FakeAdminTopicRepository();
      final router = formRouter();
      await pumpForm(tester, repo: repo, router: router);
      await tester.pumpAndSettle();
      await openCreate(tester, router);

      // Xóa mọi trường (kể cả thứ tự mặc định) để kiểm tra lỗi "để trống".
      await fillForm(tester, nameVi: '', nameEn: '', order: '');
      await save(tester);

      expect(find.text('Vui lòng nhập tên tiếng Việt.'), findsOneWidget);
      expect(find.text('Vui lòng nhập tên tiếng Anh.'), findsOneWidget);
      expect(find.text('Vui lòng nhập thứ tự hiển thị.'), findsOneWidget);
      expect(repo.createCalls, 0);
    });

    testWidgets('validate: order số thập phân → lỗi riêng', (tester) async {
      final repo = FakeAdminTopicRepository();
      final router = formRouter();
      await pumpForm(tester, repo: repo, router: router);
      await tester.pumpAndSettle();
      await openCreate(tester, router);

      await fillForm(tester, order: '1.5');
      await save(tester);
      expect(find.text('Thứ tự phải là số nguyên.'), findsOneWidget);
      expect(repo.createCalls, 0);
    });

    testWidgets('validate: nameEn không sinh slug → lỗi riêng khi tạo',
        (tester) async {
      final repo = FakeAdminTopicRepository();
      final router = formRouter();
      await pumpForm(tester, repo: repo, router: router);
      await tester.pumpAndSettle();
      await openCreate(tester, router);

      await fillForm(tester, nameEn: '!!!');
      await save(tester);
      expect(
        find.text('Tên tiếng Anh cần có chữ cái hoặc số (a–z, 0–9).'),
        findsOneWidget,
      );
      expect(repo.createCalls, 0);
    });

    testWidgets(
        'lưu thành công → createTopic đúng + SnackBar + quay về danh sách + invalidate',
        (tester) async {
      final repo = FakeAdminTopicRepository();
      final router = formRouter();
      await pumpForm(tester, repo: repo, router: router);
      await tester.pumpAndSettle();
      await openCreate(tester, router);

      await fillForm(tester); // Gia đình / Family / 1
      await save(tester);

      expect(repo.createCalls, 1);
      final created = repo.createLog.single;
      expect(created.id, 'family');
      expect(created.nameVi, 'Gia đình');
      expect(created.nameEn, 'Family');
      expect(created.totalWords, 0);
      expect(created.isActive, isFalse);
      expect(created.order, 1);

      expect(find.text('Đã lưu.'), findsOneWidget);
      expect(find.byType(AdminTopicsScreen), findsOneWidget); // đã pop về list
      // invalidate adminTopicsProvider → danh sách đọc lại
      expect(repo.fetchCalls, greaterThanOrEqualTo(2));
      await settleSnackBar(tester);
    });

    testWidgets('lỗi ghi → form ở lại + SnackBar lỗi', (tester) async {
      final repo = FakeAdminTopicRepository()
        ..createErrorToThrow = Exception('boom');
      final router = formRouter();
      await pumpForm(tester, repo: repo, router: router);
      await tester.pumpAndSettle();
      await openCreate(tester, router);

      await fillForm(tester);
      await save(tester);

      expect(find.text('Không thể lưu. Vui lòng thử lại.'), findsOneWidget);
      expect(find.byType(AdminTopicFormScreen), findsOneWidget);
      await settleSnackBar(tester);
    });

    testWidgets('hết giờ ghi → form ở lại + SnackBar cảnh báo (không pop)',
        (tester) async {
      final repo = FakeAdminTopicRepository()..createGate = Completer<void>();
      final router = formRouter();
      await pumpForm(tester, repo: repo, router: router);
      await tester.pumpAndSettle();
      await openCreate(tester, router);

      await fillForm(tester);
      await tester.ensureVisible(find.text('Lưu'));
      await tester.tap(find.text('Lưu'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 8));
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        find.text('Chưa nhận được xác nhận từ máy chủ. '
            'Hãy kiểm tra kết nối rồi tải lại danh sách.'),
        findsOneWidget,
      );
      expect(find.byType(AdminTopicFormScreen), findsOneWidget);
      expect(repo.createCalls, 1);
      await settleSnackBar(tester);
    });

    testWidgets('trùng slug → SnackBar thông báo mã đã tồn tại, form ở lại',
        (tester) async {
      final repo = FakeAdminTopicRepository()
        ..createErrorToThrow = const TopicSlugExistsException('family');
      final router = formRouter();
      await pumpForm(tester, repo: repo, router: router);
      await tester.pumpAndSettle();
      await openCreate(tester, router);

      await fillForm(tester);
      await save(tester);

      expect(
        find.text('Mã chủ đề "family" đã tồn tại. Hãy đổi tên tiếng Anh.'),
        findsOneWidget,
      );
      expect(find.byType(AdminTopicFormScreen), findsOneWidget);
      await settleSnackBar(tester);
    });

    testWidgets('hộp thoại chọn emoji hoạt động', (tester) async {
      final repo = FakeAdminTopicRepository();
      final router = formRouter();
      await pumpForm(tester, repo: repo, router: router);
      await tester.pumpAndSettle();
      await openCreate(tester, router);

      await tester.tap(find.text('Chọn biểu tượng'));
      await tester.pumpAndSettle();
      expect(find.text('Chọn biểu tượng'), findsNWidgets(2)); // nút + tiêu đề dialog

      await tester.tap(find.text('🍔'));
      await tester.pumpAndSettle();
      expect(find.text('🍔'), findsOneWidget); // icon đã đổi
    });
  });

  group('AdminTopicFormScreen — sửa', () {
    testWidgets('nạp theo id: điền sẵn dữ liệu', (tester) async {
      final repo = FakeAdminTopicRepository(topics: [
        _topic(
          id: 'family',
          nameVi: 'Gia đình',
          nameEn: 'Family',
          order: 1,
          isActive: true,
        ),
      ]);
      final router = formRouter();
      await pumpForm(tester, repo: repo, router: router);
      await tester.pumpAndSettle();
      await openEdit(tester, router, 'family');

      expect(fieldText(tester, 0), 'Gia đình');
      expect(fieldText(tester, 1), 'Family');
      expect(fieldText(tester, 2), '1');
      expect(switchValue(tester), isTrue);
    });

    testWidgets('không tìm thấy chủ đề → thông báo', (tester) async {
      final repo = FakeAdminTopicRepository();
      final router = formRouter();
      await pumpForm(tester, repo: repo, router: router);
      await tester.pumpAndSettle();
      await openEdit(tester, router, 'missing');
      expect(find.text('Không tìm thấy chủ đề.'), findsOneWidget);
    });

    testWidgets(
        'lưu thành công → updateTopic giữ id/totalWords + quay về danh sách',
        (tester) async {
      final repo = FakeAdminTopicRepository(topics: [
        _topic(id: 'family', totalWords: 5, order: 1, isActive: true),
      ]);
      final router = formRouter();
      await pumpForm(tester, repo: repo, router: router);
      await tester.pumpAndSettle();
      await openEdit(tester, router, 'family');

      await fillForm(
        tester,
        nameVi: 'Gia đình mới',
        nameEn: 'Household',
        order: '2',
      );
      await save(tester);

      expect(repo.updateCalls, 1);
      final updated = repo.updateLog.single;
      expect(updated.id, 'family');
      expect(updated.nameVi, 'Gia đình mới');
      expect(updated.nameEn, 'Household');
      expect(updated.order, 2);
      expect(updated.totalWords, 5); // giữ nguyên
      expect(find.text('Đã lưu.'), findsOneWidget);
      expect(find.byType(AdminTopicsScreen), findsOneWidget);
      expect(repo.fetchCalls, greaterThanOrEqualTo(2));
      await settleSnackBar(tester);
    });

    testWidgets('nameEn không sinh slug vẫn lưu được khi sửa', (tester) async {
      final repo = FakeAdminTopicRepository(topics: [
        _topic(id: 'family', order: 1, isActive: true),
      ]);
      final router = formRouter();
      await pumpForm(tester, repo: repo, router: router);
      await tester.pumpAndSettle();
      await openEdit(tester, router, 'family');

      await fillForm(tester, nameEn: '!!!');
      await save(tester);

      expect(repo.updateCalls, 1);
      expect(find.byType(AdminTopicsScreen), findsOneWidget);
      await settleSnackBar(tester);
    });

    testWidgets('không tràn ở 360×640, chữ 1.3x, bàn phím mở', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.view.resetViewInsets);

      final repo = FakeAdminTopicRepository();
      final router = formRouter();
      await pumpForm(tester, repo: repo, router: router);
      await tester.pumpAndSettle();
      await openCreate(tester, router);
      expect(tester.takeException(), isNull);
    });
  });
}



