import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/clock.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../learning/presentation/providers/learning_providers.dart';
import '../../../vocabulary/presentation/providers/vocabulary_providers.dart';
import '../../data/firestore_profile_reader.dart';
import '../../data/local_notifications_reminder_scheduler.dart';
import '../../domain/reminder_coordinator.dart';
import '../../domain/reminder_planner.dart';
import '../../domain/reminder_scheduler.dart';

/// Bọc plugin thật (có thể override bằng fake trong test).
final reminderSchedulerProvider = Provider<ReminderScheduler>(
  (_) => LocalNotificationsReminderScheduler(),
);

/// Công tắc nhắc học (SharedPreferences, mặc định BẬT). UI công tắc làm ở P11.
final remindersEnabledProvider =
    NotifierProvider<RemindersEnabledNotifier, bool>(RemindersEnabledNotifier.new);

class RemindersEnabledNotifier extends Notifier<bool> {
  static const _key = 'remindersEnabled';

  @override
  bool build() => ref.watch(sharedPreferencesProvider).getBool(_key) ?? true;

  Future<void> setEnabled(bool value) async {
    await ref.read(sharedPreferencesProvider).setBool(_key, value);
    state = value;
  }
}

/// Cờ 'đã hỏi xin quyền lần đầu' (auto-ask đúng một lần).
final reminderPermissionAskedProvider =
    NotifierProvider<ReminderPermissionAskedNotifier, bool>(
  ReminderPermissionAskedNotifier.new,
);

class ReminderPermissionAskedNotifier extends Notifier<bool> {
  static const _key = 'reminderPermissionAsked';

  @override
  bool build() => ref.watch(sharedPreferencesProvider).getBool(_key) ?? false;

  Future<void> markAsked() async {
    await ref.read(sharedPreferencesProvider).setBool(_key, true);
    state = true;
  }
}

/// Trạng thái hiển thị công tắc nhắc học = pref bật VÀ có quyền hệ thống.
///
/// (P11-1) Khi pref đã bật nhưng chưa có quyền (user từ chối), công tắc hiển
/// thị TẮT cho tới khi có quyền — không chỉ bám vào pref.
final reminderToggleEnabledProvider = FutureProvider.autoDispose<bool>((ref) async {
  final enabled = ref.watch(remindersEnabledProvider);
  if (!enabled) return false;
  return ref.watch(reminderSchedulerProvider).hasPermission();
});

final firestoreProfileReaderProvider = Provider<FirestoreProfileReader>(
  (ref) => FirestoreProfileReader(firestore: ref.watch(firestoreProvider)),
);

/// Điều phối nhắc học: đọc dữ liệu MỚI từ Firestore (không cache — xem
/// FirestoreProfileReader).
final reminderCoordinatorProvider = Provider<ReminderCoordinator>((ref) {
  return ReminderCoordinator(
    scheduler: ref.watch(reminderSchedulerProvider),
    planner: const ReminderPlanner(),
    progressRepository: ref.watch(progressRepositoryProvider),
    vocabularyRepository: ref.watch(vocabularyRepositoryProvider),
    topicRepository: ref.watch(topicRepositoryProvider),
    now: ref.read(nowProvider),
    loadProfile: (uid) => ref.read(firestoreProfileReaderProvider).fetchFresh(uid),
  );
});
