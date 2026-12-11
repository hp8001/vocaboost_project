import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';

import '../../../helpers/fake_reminder.dart';

void main() {
  late SharedPreferences prefs;
  late FakeReminderScheduler scheduler;
  late ProviderContainer container;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    scheduler = FakeReminderScheduler();
    container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        reminderSchedulerProvider.overrideWithValue(scheduler),
      ],
    );
    addTearDown(container.dispose);
  });

  group('reminderToggleEnabledProvider', () {
    test('pref bật + có quyền → true', () async {
      scheduler.permission = true;
      expect(await container.read(reminderToggleEnabledProvider.future), isTrue);
    });

    test('pref bật + thiếu quyền → false', () async {
      scheduler.permission = false;
      expect(await container.read(reminderToggleEnabledProvider.future), isFalse);
    });

    test('pref tắt → false (bất kể quyền)', () async {
      await prefs.setBool('remindersEnabled', false);
      scheduler.permission = true;
      expect(await container.read(reminderToggleEnabledProvider.future), isFalse);
    });
  });
}
