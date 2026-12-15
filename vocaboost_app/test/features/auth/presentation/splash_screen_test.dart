import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vocaboost_app/core/constants/asset_paths.dart';
import 'package:vocaboost_app/core/constants/auth_constants.dart';
import 'package:vocaboost_app/core/constants/ui_constants.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/auth/presentation/screens/splash_screen.dart';
import 'package:vocaboost_app/features/auth/presentation/splash_status_message.dart';
import 'package:vocaboost_app/features/profile/domain/user_profile.dart';

import '../../../helpers/fake_auth_repository.dart';

UserProfile _profile() {
  final now = DateTime.now().toUtc();
  return UserProfile(
    uid: 'u1',
    displayName: 'Minh',
    email: 'minh@example.com',
    role: 'learner',
    level: 1,
    totalXP: 0,
    currentStreak: 0,
    longestStreak: 0,
    weeklyXP: 0,
    weeklyXPResetAt: now,
    totalWordsLearned: 0,
    dailyGoal: 10,
    isDisabled: false,
    createdAt: now,
  );
}

Future<ProviderContainer> _pumpSplash(
  WidgetTester tester,
  SharedPreferences prefs,
  FakeAuthRepository repo,
) async {
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      authRepositoryProvider.overrideWithValue(repo),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: SplashScreen()),
    ),
  );
  await tester.pump();
  return container;
}

/// Đẩy hết các timer còn sót (watchdog 12s, grace 3s) để test không bị
/// "Timer is still pending". Không dùng pumpAndSettle vì spinner chạy vô hạn.
Future<void> _flushTimers(WidgetTester tester) async {
  await tester.pump(SplashConstants.splashTimeout + const Duration(seconds: 1));
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 100));
}

void expectNoTechnicalJargon(WidgetTester tester) {
  const banned = ['firebase', 'firestore', 'stream', 'google play'];
  final visible = tester
      .widgetList<Text>(find.byType(Text))
      .map((t) => t.data ?? '')
      .join('\n')
      .toLowerCase();
  for (final word in banned) {
    expect(visible.contains(word), isFalse, reason: 'Không được chứa "$word"');
  }
}

void main() {
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  testWidgets('P14a-2 — dùng logo thật thay PlaceholderImage', (tester) async {
    final repo = FakeAuthRepository();
    await _pumpSplash(tester, prefs, repo);

    final images = tester.widgetList<Image>(find.byType(Image)).toList();
    expect(images, hasLength(1));
    expect((images.single.image as AssetImage).assetName, AssetPaths.logo);
    expect(images.single.excludeFromSemantics, isTrue);
    await _flushTimers(tester);
  });

  testWidgets('D — hiển thị slogan mới, không còn slogan cũ', (tester) async {
    final repo = FakeAuthRepository();
    await _pumpSplash(tester, prefs, repo);

    expect(find.text(UiConstants.appSlogan), findsOneWidget);
    expect(find.text('Học từ vựng tiếng Anh thông minh'), findsNothing);
    await _flushTimers(tester);
  });

  group('Phần A — Việt hóa lỗi đọc hồ sơ', () {
    testWidgets('lỗi mạng (unavailable) → thông báo mạng + wifi_off + 2 nút',
        (tester) async {
      final repo = FakeAuthRepository();
      await _pumpSplash(tester, prefs, repo);

      repo.emitUid('u1');
      await tester.pump();
      repo.emitProfileError(FirebaseException(
          code: 'unavailable', message: 'mạng', plugin: 'firestore'));
      await tester.pump();

      expect(find.text(splashMsgNetwork), findsOneWidget);
      expect(find.byIcon(Icons.wifi_off_outlined), findsOneWidget);
      expect(find.text('Thử lại'), findsOneWidget);
      expect(find.text('Đăng xuất'), findsOneWidget);
      expectNoTechnicalJargon(tester);
      await _flushTimers(tester);
    });

    testWidgets('lỗi permission-denied → thông báo quyền + error_outline',
        (tester) async {
      final repo = FakeAuthRepository();
      await _pumpSplash(tester, prefs, repo);

      repo.emitUid('u1');
      await tester.pump();
      repo.emitProfileError(
          FirebaseException(code: 'permission-denied', message: 'x', plugin: 'firestore'));
      await tester.pump();

      expect(find.text(splashMsgPermission), findsOneWidget);
      expect(find.byIcon(Icons.error_outline), findsOneWidget);
      expect(find.byIcon(Icons.wifi_off_outlined), findsNothing);
      expectNoTechnicalJargon(tester);
      await _flushTimers(tester);
    });

    testWidgets('lỗi khác → thông báo chung + error_outline', (tester) async {
      final repo = FakeAuthRepository();
      await _pumpSplash(tester, prefs, repo);

      repo.emitUid('u1');
      await tester.pump();
      repo.emitProfileError(Exception('Lỗi đọc hồ sơ test'));
      await tester.pump();

      expect(find.text(splashMsgOtherError), findsOneWidget);
      expect(find.byIcon(Icons.error_outline), findsOneWidget);
      expectNoTechnicalJargon(tester);
      await _flushTimers(tester);
    });

    testWidgets('quá hạn chờ → thông báo timeout + wifi_off + 2 nút',
        (tester) async {
      final repo = FakeAuthRepository();
      await _pumpSplash(tester, prefs, repo);

      // Không phát uid/profile → auth vẫn đang tải → chỉ chờ watchdog 12s.
      await tester.pump(
          SplashConstants.splashTimeout + const Duration(seconds: 1));

      expect(find.text(splashMsgTimeout), findsOneWidget);
      expect(find.byIcon(Icons.wifi_off_outlined), findsOneWidget);
      expect(find.text('Thử lại'), findsOneWidget);
      expect(find.text('Đăng xuất'), findsOneWidget);
      expectNoTechnicalJargon(tester);
      await _flushTimers(tester);
    });
  });

  group('Phần B1 — chống nhấp nháy khi thiếu hồ sơ', () {
    testWidgets('thiếu hồ sơ < 3s → vẫn spinner, chưa có thông báo',
        (tester) async {
      final repo = FakeAuthRepository();
      await _pumpSplash(tester, prefs, repo);

      repo.emitUid('u1');
      await tester.pump();
      repo.emitProfile(null);
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text(splashMsgMissingProfile), findsNothing);
      expect(find.text('Đăng xuất'), findsNothing);
      await _flushTimers(tester);
    });

    testWidgets('thiếu hồ sơ ≥ 3s → thông báo + error_outline + 2 nút',
        (tester) async {
      final repo = FakeAuthRepository();
      await _pumpSplash(tester, prefs, repo);

      repo.emitUid('u1');
      await tester.pump();
      repo.emitProfile(null);
      await tester.pump();
      await tester.pump(
          SplashConstants.profileMissingGrace + const Duration(seconds: 1));

      expect(find.text(splashMsgMissingProfile), findsOneWidget);
      expect(find.byIcon(Icons.error_outline), findsOneWidget);
      expect(find.text('Thử lại'), findsOneWidget);
      expect(find.text('Đăng xuất'), findsOneWidget);
      expectNoTechnicalJargon(tester);
      await _flushTimers(tester);
    });

    testWidgets('hồ sơ đến lúc 2s → không hiện thông báo thiếu', (tester) async {
      final repo = FakeAuthRepository();
      await _pumpSplash(tester, prefs, repo);

      repo.emitUid('u1');
      await tester.pump();
      repo.emitProfile(null);
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));

      repo.emitProfile(_profile());
      await tester.pump();

      expect(find.text(splashMsgMissingProfile), findsNothing);
      expect(find.text('Đăng xuất'), findsNothing);
      await _flushTimers(tester);
    });

    testWidgets('trạng thái đổi giữa chừng → đặt lại bộ đếm', (tester) async {
      final repo = FakeAuthRepository();
      await _pumpSplash(tester, prefs, repo);

      repo.emitUid('u1');
      await tester.pump();
      repo.emitProfile(null);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1)); // missing 1s

      repo.emitProfile(_profile()); // hết missing
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      repo.emitProfile(null); // missing lại từ đầu
      await tester.pump();
      await tester.pump(const Duration(seconds: 2)); // mới 2s < 3s

      expect(find.text(splashMsgMissingProfile), findsNothing);

      await tester.pump(const Duration(seconds: 1)); // đủ 3s liên tục
      expect(find.text(splashMsgMissingProfile), findsOneWidget);
      await _flushTimers(tester);
    });
  });
}


