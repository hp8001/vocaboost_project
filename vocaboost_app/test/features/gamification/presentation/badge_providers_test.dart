import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:vocaboost_app/features/gamification/presentation/providers/badge_providers.dart';

import '../../../helpers/fake_badge_repositories.dart';

void main() {
  test('badgeShelfProvider đọc mỗi repository đúng một lần mỗi lần tải',
      () async {
    final masterRepo = FakeBadgeMasterRepository(
      badges: [makeBadge(id: 'words_10'), makeBadge(id: 'streak_7')],
    );
    final shelfRepo = FakeUserBadgeShelfRepository(
      badges: [
        makeUserBadge(
            badgeId: 'words_10', earnedAt: DateTime.utc(2026, 11, 29, 18)),
      ],
    );
    final container = ProviderContainer(
      overrides: [
        authStateProvider.overrideWith((ref) => Stream.value('u1')),
        badgeMasterRepositoryProvider.overrideWithValue(masterRepo),
        userBadgeShelfRepositoryProvider.overrideWithValue(shelfRepo),
      ],
    );
    addTearDown(container.dispose);
    // Giữ listener để autoDispose provider không bị dispose giữa chừng khi
    // chỉ dùng read(.future) — nếu không, future có thể không bao giờ hoàn tất.
    final listener = container.listen(badgeShelfProvider, (_, _) {});
    addTearDown(listener.close);

    final data = await container.read(badgeShelfProvider.future);
    expect(masterRepo.fetchAllCalls, 1);
    expect(shelfRepo.fetchAllCalls, 1);
    expect(data.total, 2);
    expect(data.earned, 1);
    expect(data.items.length, 2);
    expect(data.pending.map((b) => b.id), ['words_10']);

    // Làm mới (invalidate) → mỗi repository được đọc lại đúng một lần.
    container.invalidate(badgeShelfProvider);
    final refreshed = await container.read(badgeShelfProvider.future);
    expect(refreshed.total, 2);
    expect(masterRepo.fetchAllCalls, 2);
    expect(shelfRepo.fetchAllCalls, 2);
  });

  test('lỗi đọc → trạng thái lỗi', () async {
    final masterRepo = FakeBadgeMasterRepository(errorToThrow: Exception('boom'));
    final container = ProviderContainer(
      overrides: [
        authStateProvider.overrideWith((ref) => Stream.value('u1')),
        badgeMasterRepositoryProvider.overrideWithValue(masterRepo),
        userBadgeShelfRepositoryProvider
            .overrideWithValue(FakeUserBadgeShelfRepository()),
      ],
    );
    addTearDown(container.dispose);
    final listener = container.listen(badgeShelfProvider, (_, _) {});
    addTearDown(listener.close);

    final data = await container.read(badgeShelfProvider.future);
    expect(data.hasError, isTrue);
    expect(data.total, 0);
  });

  test('chưa đăng nhập → dữ liệu rỗng', () async {
    final container = ProviderContainer(
      overrides: [
        authStateProvider.overrideWith((ref) => Stream.value(null)),
        badgeMasterRepositoryProvider.overrideWithValue(FakeBadgeMasterRepository()),
        userBadgeShelfRepositoryProvider
            .overrideWithValue(FakeUserBadgeShelfRepository()),
      ],
    );
    addTearDown(container.dispose);
    final listener = container.listen(badgeShelfProvider, (_, _) {});
    addTearDown(listener.close);

    final data = await container.read(badgeShelfProvider.future);
    expect(data.total, 0);
    expect(data.items, isEmpty);
  });
}
