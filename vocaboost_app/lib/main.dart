import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/dev/firebase_smoke_test.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/clock.dart';
import 'core/utils/orientation_lock.dart';
import 'core/widgets/text_scale_clamp.dart';
import 'features/auth/presentation/providers/auth_providers.dart';
import 'features/gamification/data/firestore_study_session_sink.dart';
import 'features/gamification/data/reschedule_after_session_sink.dart';
import 'features/gamification/presentation/providers/reminder_lifecycle_controller.dart';
import 'features/gamification/presentation/providers/reminder_providers.dart';
import 'features/learning/presentation/providers/learning_providers.dart';
import 'features/profile/domain/user_profile.dart';
import 'features/vocabulary/presentation/providers/vocabulary_providers.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await lockPortraitOrientation();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runFirebaseSmokeTest();
  final prefs = await SharedPreferences.getInstance();
  runApp(ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      // P8-2: writer thật ghi users/{uid}/sessions, cập nhật users và trao
      // huy hiệu bằng một WriteBatch. Default của studySessionSinkProvider vẫn
      // là Noop (test cũ không đụng Firebase).
      studySessionSinkProvider.overrideWith(
        (ref) => RescheduleAfterSessionSink(
          inner: FirestoreStudySessionSink(
            firestore: ref.watch(firestoreProvider),
            currentUid: () => ref.read(authStateProvider).value,
            now: ref.read(nowProvider),
          ),
          // P10-5: sau khi phiên đã ghi xong → reschedule nhắc học (best-effort,
          // đọc hồ sơ MỚI từ Firestore — currentStreak/lastStudyDate mới).
          onAccepted: () async {
            final uid = ref.read(authStateProvider).value;
            if (uid == null) return;
            final coordinator = ref.read(reminderCoordinatorProvider);
            final enabled = ref.read(remindersEnabledProvider);
            await coordinator.reschedule(uid: uid, remindersEnabled: enabled);
          },
        ),
      ),
    ],
    child: const VocaBoostApp(),
  ));
}

/// Kích hoạt prefetch dữ liệu offline khi hồ sơ hợp lệ (ready, không isDisabled).
///
/// Toàn bộ việc đọc coordinator và chạy `runIfDue` nằm trong MỘT hàm bọc
/// try/catch nuốt mọi lỗi (best-effort) — không bao giờ làm sập app, kể cả
/// khi provider chưa thể dựng (vd. trong test chưa override firestoreProvider).
void _attemptOfflinePrefetch(WidgetRef ref, UserProfile? profile) {
  if (profile == null || profile.isDisabled) return;
  unawaited(() async {
    try {
      await ref.read(prefetchCoordinatorProvider).runIfDue();
    } catch (_) {
      // Best-effort: im lặng.
    }
  }());
}

class VocaBoostApp extends ConsumerWidget {
  const VocaBoostApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Theo dõi hồ sơ: tài khoản bị khóa (isDisabled == true) sẽ được tự
    // động đăng xuất + thông báo.
    // Chỉ signOut + thông báo MỘT lần khi chuyển từ không-khóa sang khóa
    // (so previous/next), tránh lặp khi hồ sơ tiếp tục cập nhật khi vẫn
    // đang bị vô hiệu hóa.
    ref.listen(currentUserProfileProvider, (previous, next) {
      final wasDisabled = previous?.value?.isDisabled ?? false;
      final nowDisabled = next.value?.isDisabled ?? false;
      if (!wasDisabled && nowDisabled) {
        unawaited(ref.read(authRepositoryProvider).signOut());
        rootScaffoldMessengerKey.currentState
          ?..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(content: Text('Tài khoản đã bị vô hiệu hóa')),
          );
      }
    });

    // Kích hoạt prefetch + reschedule nhắc học khi hồ sơ hợp lệ (ready, không
    // isDisabled). Reschedule từ hồ sơ chỉ chạy MỘT lần/uid/mỗi lần mở app
    // (dedupe bên trong ReminderLifecycleController); các lần sau do decorator
    // sau phiên học (xem override studySessionSinkProvider).
    ref.listen(currentUserProfileProvider, (previous, next) {
      _attemptOfflinePrefetch(ref, next.value);
      unawaited(ref.read(reminderLifecycleControllerProvider).onProfileChanged(next.value));
    });

    // Đăng xuất (uid non-null → null): hủy toàn bộ lịch nhắc.
    ref.listen(authStateProvider, (previous, next) {
      if (previous?.value != null && next.value == null) {
        unawaited(ref.read(reminderLifecycleControllerProvider).onAuthChanged(null));
      }
    });

    return MaterialApp.router(
      title: 'VocaBoost',
      theme: AppTheme.light(),
      routerConfig: ref.watch(goRouterProvider),
      scaffoldMessengerKey: rootScaffoldMessengerKey,
      builder: (context, child) =>
          TextScaleClamp(child: child ?? const SizedBox.shrink()),
    );
  }
}