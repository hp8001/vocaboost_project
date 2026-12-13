import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:vocaboost_app/features/admin/domain/admin_topic_repository.dart';
import 'package:vocaboost_app/features/admin/domain/admin_vocab_repository.dart';
import 'package:vocaboost_app/features/admin/presentation/providers/admin_topic_providers.dart';
import 'package:vocaboost_app/features/admin/presentation/providers/admin_vocab_providers.dart';
import 'package:vocaboost_app/features/admin/presentation/screens/admin_vocab_form_screen.dart';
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
  int totalWords = 0,
}) =>
    Topic(
      id: id,
      nameVi: nameVi,
      nameEn: nameEn,
      icon: 'x',
      totalWords: totalWords,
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

GoRouter formRouter() => GoRouter(
      initialLocation: '/admin/vocab',
      routes: [
        GoRoute(
          path: '/admin/vocab',
          builder: (_, _) => const AdminVocabScreen(),
        ),
        GoRoute(
          path: '/admin/vocab/create/:topicId',
          builder: (context, state) => AdminVocabFormScreen(
            topicId: state.pathParameters['topicId']!,
          ),
        ),
        GoRoute(
          path: '/admin/vocab/edit/:wordId',
          builder: (context, state) => AdminVocabFormScreen(
            wordId: state.pathParameters['wordId']!,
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
  required FakeAdminVocabRepository repo,
  GoRouter? router,
}) async {
  final r = router ?? formRouter();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        adminTopicRepositoryProvider.overrideWithValue(
          FakeAdminTopicRepository(topics: repo.topics),
        ),
        adminVocabRepositoryProvider.overrideWithValue(repo),
      ],
      child: MaterialApp.router(routerConfig: r),
    ),
  );
  await tester.pump();
  await tester.pump();
}

Future<void> openCreate(WidgetTester tester, GoRouter router, String topicId) async {
  unawaited(router.push('/admin/vocab/create/$topicId'));
  await tester.pumpAndSettle();
}

Future<void> openEdit(WidgetTester tester, GoRouter router, String wordId) async {
  unawaited(router.push('/admin/vocab/edit/$wordId'));
  await tester.pumpAndSettle();
}

Future<void> fillTextFields(
  WidgetTester tester, {
  String word = 'mother',
  String meaning = 'mẹ',
  String ipa = '/ˈmʌðər/',
  String exampleEn = 'My mother cooks dinner.',
  String exampleVi = 'Mẹ tôi nấu bữa tối.',
}) async {
  final fields = find.byType(TextField);
  await tester.enterText(fields.at(0), word);
  await tester.enterText(fields.at(1), meaning);
  await tester.enterText(fields.at(2), ipa);
  await tester.enterText(fields.at(3), exampleEn);
  await tester.enterText(fields.at(4), exampleVi);
}

Future<void> selectDropdown(WidgetTester tester, int index, String option) async {
  final field = find.byType(DropdownButtonFormField<String>).at(index);
  await tester.scrollUntilVisible(
    field,
    100,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
  await tester.tap(field, warnIfMissed: false);
  await tester.pumpAndSettle();
  final menuItem = find.text(option).last;
  await tester.scrollUntilVisible(
    menuItem,
    100,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.tap(menuItem, warnIfMissed: false);
  await tester.pumpAndSettle();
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
  group('AdminVocabFormScreen — tạo mới', () {
    testWidgets('mặc định: topic đặt sẵn theo route, Switch BẬT',
        (tester) async {
      final repo = FakeAdminVocabRepository(topics: [_topic()]);
      final router = formRouter();
      await pumpForm(tester, repo: repo, router: router);
      await tester.pumpAndSettle();
      await openCreate(tester, router, 'family');

      expect(find.text('Gia đình'), findsOneWidget); // dropdown topic đã chọn
      expect(switchValue(tester), isTrue);
      expect(find.text('Xóa từ'), findsNothing);
    });

    testWidgets('validate: để trống → lỗi theo trường, không gọi create',
        (tester) async {
      final repo = FakeAdminVocabRepository(topics: [_topic()]);
      final router = formRouter();
      await pumpForm(tester, repo: repo, router: router);
      await tester.pumpAndSettle();
      await openCreate(tester, router, 'family');

      await fillTextFields(
        tester,
        word: '',
        meaning: '',
        ipa: '',
        exampleEn: '',
        exampleVi: '',
      );
      await save(tester);

      expect(find.text('Vui lòng nhập từ.'), findsOneWidget);
      expect(find.text('Vui lòng nhập nghĩa.'), findsOneWidget);
      expect(find.text('Vui lòng nhập phiên âm.'), findsOneWidget);
      expect(find.text('Vui lòng nhập ví dụ tiếng Anh.'), findsOneWidget);
      expect(find.text('Vui lòng nhập ví dụ tiếng Việt.'), findsOneWidget);
      expect(find.text('Vui lòng chọn loại từ.'), findsOneWidget);
      expect(find.text('Vui lòng chọn mức CEFR.'), findsOneWidget);
      expect(repo.createCalls, 0);
    });

    testWidgets('validate: từ quá 50 ký tự → lỗi', (tester) async {
      final repo = FakeAdminVocabRepository(topics: [_topic()]);
      final router = formRouter();
      await pumpForm(tester, repo: repo, router: router);
      await tester.pumpAndSettle();
      await openCreate(tester, router, 'family');

      await fillTextFields(tester, word: 'a' * 51);
      await save(tester);
      expect(find.text('từ không được quá 50 ký tự.'), findsOneWidget);
      expect(repo.createCalls, 0);
    });

    testWidgets(
        'lưu thành công → createVocabulary đúng + SnackBar + pop + invalidate',
        (tester) async {
      final repo = FakeAdminVocabRepository(topics: [_topic(totalWords: 5)]);
      final router = formRouter();
      await pumpForm(tester, repo: repo, router: router);
      await tester.pumpAndSettle();
      await openCreate(tester, router, 'family');

      await fillTextFields(tester);
      await selectDropdown(tester, 1, 'danh từ');
      await selectDropdown(tester, 2, 'A1');
      await save(tester);

      expect(repo.createCalls, 1);
      final created = repo.createLog.single;
      expect(created.word, 'mother');
      expect(created.topicId, 'family');
      expect(created.partOfSpeech, 'n');
      expect(created.cefrLevel, 'A1');
      expect(created.isActive, isTrue);
      expect(repo.topics.single.totalWords, 6);

      expect(find.text('Đã lưu.'), findsOneWidget);
      expect(find.byType(AdminVocabScreen), findsOneWidget); // đã pop về list
      expect(repo.fetchByTopicCalls, greaterThanOrEqualTo(2)); // invalidate list
      await settleSnackBar(tester);
    });

    testWidgets('lỗi ghi → form ở lại + SnackBar lỗi', (tester) async {
      final repo = FakeAdminVocabRepository(topics: [_topic()])
        ..createErrorToThrow = Exception('boom');
      final router = formRouter();
      await pumpForm(tester, repo: repo, router: router);
      await tester.pumpAndSettle();
      await openCreate(tester, router, 'family');

      await fillTextFields(tester);
      await selectDropdown(tester, 1, 'danh từ');
      await selectDropdown(tester, 2, 'A1');
      await save(tester);

      expect(find.text('Không thể lưu. Vui lòng thử lại.'), findsOneWidget);
      expect(find.byType(AdminVocabFormScreen), findsOneWidget);
      await settleSnackBar(tester);
    });

    testWidgets('hết giờ ghi → form ở lại + SnackBar cảnh báo (không pop)',
        (tester) async {
      final repo = FakeAdminVocabRepository(topics: [_topic()])
        ..createGate = Completer<void>();
      final router = formRouter();
      await pumpForm(tester, repo: repo, router: router);
      await tester.pumpAndSettle();
      await openCreate(tester, router, 'family');

      await fillTextFields(tester);
      await selectDropdown(tester, 1, 'danh từ');
      await selectDropdown(tester, 2, 'A1');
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
      expect(find.byType(AdminVocabFormScreen), findsOneWidget);
      expect(repo.createCalls, 1);
      await settleSnackBar(tester);
    });

    testWidgets('TopicNotFoundException → "Chủ đề không tồn tại." + form ở lại',
        (tester) async {
      final repo = FakeAdminVocabRepository(topics: [_topic()])
        ..createErrorToThrow = TopicNotFoundException('family');
      final router = formRouter();
      await pumpForm(tester, repo: repo, router: router);
      await tester.pumpAndSettle();
      await openCreate(tester, router, 'family');

      await fillTextFields(tester);
      await selectDropdown(tester, 1, 'danh từ');
      await selectDropdown(tester, 2, 'A1');
      await save(tester);

      expect(find.text('Chủ đề không tồn tại.'), findsOneWidget);
      expect(find.byType(AdminVocabFormScreen), findsOneWidget);
      await settleSnackBar(tester);
    });

    testWidgets(
        'route create/:topicId với topicId không có trong danh sách → không crash, dropdown trống, Lưu → "Chủ đề không tồn tại."',
        (tester) async {
      final repo = FakeAdminVocabRepository(topics: [_topic(id: 'travel')]);
      final router = formRouter();
      await pumpForm(tester, repo: repo, router: router);
      await tester.pumpAndSettle();
      await openCreate(tester, router, 'family'); // 'family' không có trong topics

      expect(tester.takeException(), isNull); // không crash
      // Dropdown chủ đề trống (không hiển thị lựa chọn nào).
      expect(find.text('Gia đình'), findsNothing);

      await fillTextFields(tester);
      await selectDropdown(tester, 1, 'danh từ'); // pos (topic dropdown ở index 0)
      await selectDropdown(tester, 2, 'A1');
      await save(tester);

      expect(find.text('Chủ đề không tồn tại.'), findsOneWidget);
      expect(find.byType(AdminVocabFormScreen), findsOneWidget);
      await settleSnackBar(tester);
    });
  });

  group('AdminVocabFormScreen — sửa', () {
    testWidgets('nạp theo id: điền sẵn dữ liệu, topic chỉ hiển thị',
        (tester) async {
      final repo = FakeAdminVocabRepository(
        topics: [_topic()],
        vocabularies: [_word(isActive: true)],
      );
      final router = formRouter();
      await pumpForm(tester, repo: repo, router: router);
      await tester.pumpAndSettle();
      await openEdit(tester, router, 'w1');

      expect(find.text('mother'), findsOneWidget);
      expect(find.text('Gia đình'), findsOneWidget); // topic read-only
      expect(switchValue(tester), isTrue);
      expect(find.text('Xóa từ'), findsOneWidget);
    });

    testWidgets('không tìm thấy từ vựng → thông báo', (tester) async {
      final repo = FakeAdminVocabRepository(topics: [_topic()]);
      final router = formRouter();
      await pumpForm(tester, repo: repo, router: router);
      await tester.pumpAndSettle();
      await openEdit(tester, router, 'missing');
      expect(find.text('Không tìm thấy từ vựng.'), findsOneWidget);
    });

    testWidgets('loại từ / CEFR lạ → dropdown trống + bắt buộc chọn lại',
        (tester) async {
      final repo = FakeAdminVocabRepository(
        topics: [_topic()],
        vocabularies: [
          Vocabulary(
            id: 'w1',
            word: 'mother',
            meaning: 'mẹ',
            ipa: '/x/',
            exampleEn: 'e',
            exampleVi: 'v',
            topicId: 'family',
            partOfSpeech: 'zzz', // giá trị lạ
            cefrLevel: 'C2', // giá trị lạ
            isActive: true,
          ),
        ],
      );
      final router = formRouter();
      await pumpForm(tester, repo: repo, router: router);
      await tester.pumpAndSettle();
      await openEdit(tester, router, 'w1');

      await save(tester); // chưa chọn lại pos/cefr
      expect(find.text('Vui lòng chọn loại từ.'), findsOneWidget);
      expect(find.text('Vui lòng chọn mức CEFR.'), findsOneWidget);
      expect(repo.updateCalls, 0);
    });

    testWidgets('lưu thành công → updateVocabulary giữ id/topicId + pop + invalidate',
        (tester) async {
      final repo = FakeAdminVocabRepository(
        topics: [_topic(totalWords: 5)],
        vocabularies: [_word(id: 'w1', isActive: true)],
      );
      final router = formRouter();
      await pumpForm(tester, repo: repo, router: router);
      await tester.pumpAndSettle();
      await openEdit(tester, router, 'w1');

      await fillTextFields(tester, word: 'mom');
      await save(tester);

      expect(repo.updateCalls, 1);
      final updated = repo.updateLog.single;
      expect(updated.id, 'w1');
      expect(updated.topicId, 'family');
      expect(updated.word, 'mom');
      expect(updated.partOfSpeech, 'n');
      expect(updated.cefrLevel, 'A1');
      expect(find.text('Đã lưu.'), findsOneWidget);
      expect(find.byType(AdminVocabScreen), findsOneWidget);
      expect(repo.fetchByTopicCalls, greaterThanOrEqualTo(2));
      await settleSnackBar(tester);
    });

    testWidgets('VocabularyNotFoundException khi lưu → thông báo + form ở lại + invalidate',
        (tester) async {
      final repo = FakeAdminVocabRepository(
        topics: [_topic()],
        vocabularies: [_word(id: 'w1')],
      )..updateErrorToThrow = VocabularyNotFoundException('w1');
      final router = formRouter();
      await pumpForm(tester, repo: repo, router: router);
      await tester.pumpAndSettle();
      await openEdit(tester, router, 'w1');

      await save(tester);

      expect(find.text('Từ vựng không còn tồn tại.'), findsOneWidget);
      expect(find.byType(AdminVocabFormScreen), findsOneWidget);
      await settleSnackBar(tester);
    });

    testWidgets('lỗi khác khi lưu → form ở lại + SnackBar lỗi', (tester) async {
      final repo = FakeAdminVocabRepository(
        topics: [_topic()],
        vocabularies: [_word(id: 'w1')],
      )..updateErrorToThrow = Exception('boom');
      final router = formRouter();
      await pumpForm(tester, repo: repo, router: router);
      await tester.pumpAndSettle();
      await openEdit(tester, router, 'w1');

      await save(tester);

      expect(find.text('Không thể lưu. Vui lòng thử lại.'), findsOneWidget);
      expect(find.byType(AdminVocabFormScreen), findsOneWidget);
      await settleSnackBar(tester);
    });
  });

  group('AdminVocabFormScreen — xóa từ', () {
    Future<void> openDeleteConfirm(WidgetTester tester) async {
      await tester.ensureVisible(find.text('Xóa từ'));
      await tester.tap(find.text('Xóa từ'));
      await tester.pumpAndSettle();
    }

    testWidgets('Hủy → không xóa, form ở lại', (tester) async {
      final repo = FakeAdminVocabRepository(
        topics: [_topic()],
        vocabularies: [_word(id: 'w1', isActive: true)],
      );
      final router = formRouter();
      await pumpForm(tester, repo: repo, router: router);
      await tester.pumpAndSettle();
      await openEdit(tester, router, 'w1');

      await openDeleteConfirm(tester);
      expect(find.text('Xóa từ vựng?'), findsOneWidget);
      expect(find.textContaining('sẽ bị xóa vĩnh viễn'), findsOneWidget);

      await tester.tap(find.widgetWithText(TextButton, 'Hủy'));
      await tester.pumpAndSettle();
      expect(repo.deleteCalls, 0);
      expect(find.byType(AdminVocabFormScreen), findsOneWidget);
    });

    testWidgets('xác nhận Xóa → deleteVocabulary + SnackBar + pop + invalidate',
        (tester) async {
      final repo = FakeAdminVocabRepository(
        topics: [_topic(totalWords: 5)],
        vocabularies: [_word(id: 'w1', isActive: true)],
      );
      final router = formRouter();
      await pumpForm(tester, repo: repo, router: router);
      await tester.pumpAndSettle();
      await openEdit(tester, router, 'w1');

      await openDeleteConfirm(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Xóa'));
      await tester.pumpAndSettle();

      expect(repo.deleteCalls, 1);
      expect(repo.deleteLog, ['w1']);
      expect(find.text('Đã xóa.'), findsOneWidget);
      expect(find.byType(AdminVocabScreen), findsOneWidget);
      expect(repo.fetchByTopicCalls, greaterThanOrEqualTo(2));
      expect(repo.topics.single.totalWords, 4);
      await settleSnackBar(tester);
    });

    testWidgets('VocabularyNotFoundException khi xóa → thông báo + form ở lại',
        (tester) async {
      final repo = FakeAdminVocabRepository(
        topics: [_topic()],
        vocabularies: [_word(id: 'w1')],
      )..deleteErrorToThrow = VocabularyNotFoundException('w1');
      final router = formRouter();
      await pumpForm(tester, repo: repo, router: router);
      await tester.pumpAndSettle();
      await openEdit(tester, router, 'w1');

      await openDeleteConfirm(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Xóa'));
      await tester.pumpAndSettle();

      expect(find.text('Từ vựng không còn tồn tại.'), findsOneWidget);
      expect(find.byType(AdminVocabFormScreen), findsOneWidget);
      await settleSnackBar(tester);
    });

    testWidgets('lỗi khác khi xóa → form ở lại + SnackBar lỗi riêng',
        (tester) async {
      final repo = FakeAdminVocabRepository(
        topics: [_topic()],
        vocabularies: [_word(id: 'w1')],
      )..deleteErrorToThrow = Exception('boom');
      final router = formRouter();
      await pumpForm(tester, repo: repo, router: router);
      await tester.pumpAndSettle();
      await openEdit(tester, router, 'w1');

      await openDeleteConfirm(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Xóa'));
      await tester.pumpAndSettle();

      expect(find.text('Không thể xóa. Vui lòng thử lại.'), findsOneWidget);
      expect(find.byType(AdminVocabFormScreen), findsOneWidget);
      await settleSnackBar(tester);
    });

    testWidgets('hết giờ khi xóa → form ở lại + SnackBar cảnh báo (không pop)',
        (tester) async {
      final repo = FakeAdminVocabRepository(
        topics: [_topic()],
        vocabularies: [_word(id: 'w1')],
      )..deleteGate = Completer<void>();
      final router = formRouter();
      await pumpForm(tester, repo: repo, router: router);
      await tester.pumpAndSettle();
      await openEdit(tester, router, 'w1');

      await openDeleteConfirm(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Xóa'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 8));
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        find.text('Chưa nhận được xác nhận từ máy chủ. '
            'Hãy kiểm tra kết nối rồi tải lại danh sách.'),
        findsOneWidget,
      );
      expect(find.byType(AdminVocabFormScreen), findsOneWidget);
      expect(repo.deleteCalls, 1);
      await settleSnackBar(tester);
    });

    testWidgets('không tràn ở 360×640, chữ 1.3x, bàn phím mở (tạo mới)',
        (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.view.resetViewInsets);

      final repo = FakeAdminVocabRepository(topics: [_topic()]);
      final router = formRouter();
      await pumpForm(tester, repo: repo, router: router);
      await tester.pumpAndSettle();
      await openCreate(tester, router, 'family');
      expect(tester.takeException(), isNull);
    });
  });
}




