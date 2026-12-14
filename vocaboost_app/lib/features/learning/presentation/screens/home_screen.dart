import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/profile_constants.dart';
import '../../../../core/constants/ui_constants.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/clock.dart';
import '../../../../core/widgets/app_bottom_nav.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_progress_bar.dart';
import '../../../../core/widgets/app_top_bar.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../gamification/domain/level_calculator.dart';
import '../../../gamification/domain/streak_manager.dart';
import '../../../gamification/presentation/widgets/reminder_permission_gate.dart';
import '../../../profile/domain/user_profile.dart';
import '../../../profile/presentation/widgets/user_avatar.dart';
import '../../../vocabulary/domain/topic.dart';
import '../../../vocabulary/data/caching_vocabulary_repository.dart';
import '../../../vocabulary/presentation/providers/vocabulary_providers.dart';
import '../../domain/topic_mastery.dart';
import '../providers/home_goal_providers.dart';
import '../providers/home_providers.dart';
import '../widgets/home_progress_cards.dart';

/// L02 — Trang chủ thật (P8-3).
///
/// Giữ `resizeToAvoidBottomInset: false` (P-FIX-HOME): Home không có ô nhập chữ
/// nên không thu hẹp body khi bàn phím đóng. Khu "Luyện tập" hiện ở mọi
/// trạng thái (loading/error/data) để không chặn lối vào quiz.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  static String _greetingName(String? displayName) {
    if (displayName == null) return 'bạn';
    final parts = displayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .toList();
    return parts.isEmpty ? 'bạn' : parts.last;
  }

  static Future<void> _refresh(WidgetRef ref) async {
    // P17b: kéo để làm mới cũng xóa cache fetchAllActive (nếu repo là
    // VocabularyCache) để dữ liệu từ mới được đọc lại từ Firestore.
    final vocabRepo = ref.read(vocabularyRepositoryProvider);
    if (vocabRepo is VocabularyCache) {
      (vocabRepo as VocabularyCache).clear();
    }
    ref.invalidate(homeOverviewProvider);
    ref.invalidate(homeTodayLearnedProvider);
    ref.invalidate(homeForecastProvider);
    for (final provider in [
      homeOverviewProvider,
      homeTodayLearnedProvider,
      homeForecastProvider,
    ]) {
      try {
        await ref.read(provider.future);
      } catch (_) {
        // Best-effort: các provider đều bắt lỗi và trả trạng thái error.
      }
    }
  }

  /// Mở một route làm thay đổi tiến độ rồi, khi quay về, làm mới dữ liệu Home.
  ///
  /// Các màn con (ôn tập/học/quiz) lưu tiến độ bằng `repo.save()` fire-and-forget
  /// (unawaited) — nếu invalidate NGAY sau pop, fetchAll có thể chạy trước khi
  /// write commit và thấy dữ liệu cũ (số từ đến hạn không giảm). Vì vậy chờ một
  /// khoảng ngắn để các write kịp commit trước khi đọc lại.
  Future<void> _openProgressRoute(
    BuildContext context,
    WidgetRef ref,
    String path,
  ) async {
    await context.push(path);
    if (!context.mounted) return;
    await Future<void>.delayed(const Duration(milliseconds: 400));
    if (context.mounted) {
      ref.invalidate(homeOverviewProvider);
      ref.invalidate(homeTodayLearnedProvider);
      ref.invalidate(homeForecastProvider);
    }
  }

  Future<void> _onNavSelected(
    BuildContext context,
    WidgetRef ref,
    int index,
  ) async {
    if (index == 1) {
      context.go('/topics');
      return;
    }
    if (index == 2) {
      await _openProgressRoute(context, ref, '/review');
      return;
    }
    if (index == 3) {
      context.go('/leaderboard');
      return;
    }
    if (index == 4) {
      context.go('/profile');
      return;
    }
  }

  static Widget _avatarIcon(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        shape: BoxShape.circle,
      ),
      child: Icon(Icons.person, size: 16, color: scheme.onPrimaryContainer),
    );
  }

  /// Avatar góc trên bên phải: dùng UserAvatar khi có hồ sơ (ảnh Google hoặc
  /// chữ cái đầu theo uid); chưa có hồ sơ (tải/null/error) → giữ icon người cũ
  /// nhưng vẫn bấm được tới /profile.
  static Widget _buildAvatar(BuildContext context, UserProfile? profile) {
    if (profile != null) {
      return UserAvatar(
        displayName: profile.displayName,
        uid: profile.uid,
        photoUrl: profile.photoUrl,
        radius: ProfileConstants.avatarSmallRadius,
      );
    }
    return _avatarIcon(context);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(currentUserProfileProvider);
    final name = _greetingName(profileAsync.value?.displayName);

    return Scaffold(
      // Không thu hẹp body theo bàn phím (Home không có ô nhập chữ).
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        child: Column(
          children: [
            // P10-5: tự hỏi xin quyền thông báo lần đầu vào Home (rỗng, không hiển thị).
            const ReminderPermissionGate(),
            AppTopBar(
              title: 'Xin chào, $name',
              trailing: IconButton(
                key: const Key('homeAvatarButton'),
                tooltip: 'Hồ sơ',
                icon: _buildAvatar(context, profileAsync.value),
                onPressed: () => context.go('/profile'),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => _refresh(ref),
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildProfileBlock(context, ref),
                      const SizedBox(height: 16),
                      _buildDueBlock(context, ref),
                      const SizedBox(height: 24),
                      const HomeGoalCard(),
                      const SizedBox(height: 16),
                      const HomeForecastCard(),
                      const SizedBox(height: 24),
                      _buildSuggestionsBlock(context, ref),
                      const SizedBox(height: 24),
                      const Divider(),
                      const SizedBox(height: 12),
                      _TempToolsSection(
                        onOpenRoute: (path) =>
                            _openProgressRoute(context, ref, path),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            _HomeBottomNav(
              onSelected: (index) => _onNavSelected(context, ref, index),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileBlock(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(currentUserProfileProvider);
    final profile = profileAsync.value;
    if (profile != null) {
      final now = ref.watch(nowProvider)();
      final streak = const StreakManager().effectiveStreak(
            lastStudyDate: profile.lastStudyDate,
            currentStreak: profile.currentStreak,
            now: now,
          );
      final lp = const LevelCalculator().progressFor(profile.totalXP);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _StreakChip(streak: streak),
          const SizedBox(height: 12),
          _LevelCard(level: lp.level, fraction: lp.fraction, label: lp.label),
        ],
      );
    }
    if (profileAsync.hasError) {
      return _InlineError(
        message: 'Không thể tải hồ sơ.',
        onRetry: () => ref.invalidate(currentUserProfileProvider),
      );
    }
    return const SizedBox(
      height: 64,
      child: Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    );
  }

  Widget _buildDueBlock(BuildContext context, WidgetRef ref) {
    final overviewAsync = ref.watch(homeOverviewProvider);
    final failed =
        overviewAsync.hasError || (overviewAsync.value?.hasError ?? false);
    final due =
        overviewAsync.hasValue && !failed ? overviewAsync.value!.dueCount : null;
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return AppCard(
      key: const Key('homeDueCard'),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Từ cần ôn hôm nay',
            style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                due?.toString() ?? '—',
                key: const Key('homeDueCount'),
                style: textTheme.headlineSmall,
              ),
              const SizedBox(width: 4),
              Text(
                'từ đến hạn',
                style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
          if (failed) ...[
            const SizedBox(height: 8),
            _InlineError(
              message: 'Không thể tải số từ đến hạn.',
              onRetry: () => ref.invalidate(homeOverviewProvider),
            ),
          ],
          const SizedBox(height: 12),
          AppButton(
            label: 'Bắt đầu ôn',
            expanded: true,
            onPressed: () => _openProgressRoute(context, ref, '/review'),
          ),
        ],
      ),
    );
  }

  Widget _buildSuggestionsBlock(BuildContext context, WidgetRef ref) {
    final overviewAsync = ref.watch(homeOverviewProvider);
    final failed =
        overviewAsync.hasError || (overviewAsync.value?.hasError ?? false);
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    Widget content;
    if (failed) {
      content = _InlineError(
        message: 'Không thể tải gợi ý chủ đề.',
        onRetry: () => ref.invalidate(homeOverviewProvider),
      );
    } else if (overviewAsync.isLoading) {
      content = const Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    } else {
      final overview = overviewAsync.value!;
      final suggestions = overview.suggestions;
      if (suggestions.isEmpty) {
        content = Text(
          'Học hoặc ôn vài từ để nhận gợi ý chủ đề.',
          key: const Key('homeSuggestionsEmpty'),
          style: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        );
      } else {
        final topicsById = {for (final t in overview.activeTopics) t.id: t};
        content = Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < suggestions.length; i++) ...[
              if (i > 0) const SizedBox(width: 16),
              Expanded(
                child: _SuggestionCard(
                  topic: topicsById[suggestions[i].topicId],
                  showPercent: true,
                  mastered: overview.masteredByTopic[suggestions[i].topicId] ?? 0,
                  onLearn: () => _openProgressRoute(
                    context,
                    ref,
                    '/learn/${suggestions[i].topicId}',
                  ),
                ),
              ),
            ],
          ],
        );
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Chủ đề cần ôn nhất', style: textTheme.titleMedium),
            ),
            TextButton(
              onPressed: () => context.go('/topics'),
              child: const Text('Xem tất cả'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        content,
      ],
    );
  }
}

class _StreakChip extends StatelessWidget {
  const _StreakChip({required this.streak});

  final int streak;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      key: const Key('homeStreakChip'),
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: scheme.warningContainer,
        borderRadius: BorderRadius.circular(100),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.local_fire_department, size: 16, color: scheme.warning),
          const SizedBox(width: 6),
          Text(
            '$streak ngày',
            style: textTheme.labelMedium?.copyWith(color: scheme.warning),
          ),
        ],
      ),
    );
  }
}

class _LevelCard extends StatelessWidget {
  const _LevelCard({
    required this.level,
    required this.fraction,
    required this.label,
  });

  final int level;
  final double fraction;
  final String label;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      key: const Key('homeLevelCard'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      child: Row(
        children: [
          Text('Cấp $level', style: textTheme.bodyMedium),
          const SizedBox(width: 16),
          Expanded(child: AppProgressBar(value: fraction)),
          const SizedBox(width: 16),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            message,
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ),
        TextButton(onPressed: onRetry, child: const Text('Thử lại')),
      ],
    );
  }
}

class _SuggestionCard extends StatelessWidget {
  const _SuggestionCard({
    required this.topic,
    required this.showPercent,
    required this.mastered,
    required this.onLearn,
  });

  final Topic? topic;
  final bool showPercent;
  final int mastered;
  final VoidCallback onLearn;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final t = topic;
    if (t == null) {
      return AppCard(
        padding: const EdgeInsets.all(14),
        child: Text(
          'Chủ đề không khả dụng',
          style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
      );
    }
    final percent =
        TopicMastery.masteryPercent(mastered: mastered, total: t.totalWords);
    return AppCard(
      key: Key('homeSuggestionCard_${t.id}'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(t.icon, style: const TextStyle(fontSize: 14)),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 40,
            child: Text(
              t.nameVi,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: textTheme.titleSmall,
            ),
          ),
          const SizedBox(height: 8),
          if (showPercent) ...[
            Text(
              '$percent% hoàn thành',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            AppProgressBar(value: percent / 100),
          ],
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: AppButton(
              label: 'Học ngay',
              variant: AppButtonVariant.text,
              horizontalPadding: 8,
              onPressed: onLearn,
            ),
          ),
        ],
      ),
    );
  }
}

class _TempToolsSection extends StatelessWidget {
  const _TempToolsSection({
    required this.onOpenRoute,
  });

  /// Mở một route làm thay đổi tiến độ (sẽ làm mới Home khi quay về).
  final Future<void> Function(String path) onOpenRoute;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final items = <({String label, IconData icon, VoidCallback onTap})>[
      (
        label: 'Xem chủ đề',
        icon: Icons.menu_book_outlined,
        onTap: () => context.go('/topics'),
      ),
      (
        label: 'Ôn tập',
        icon: Icons.refresh,
        onTap: () => onOpenRoute('/review'),
      ),
      (
        label: 'Trắc nghiệm',
        icon: Icons.quiz_outlined,
        onTap: () => onOpenRoute('/quiz/mc'),
      ),
      (
        label: 'Điền từ',
        icon: Icons.edit_note,
        onTap: () => onOpenRoute('/quiz/fill'),
      ),
      (
        label: 'Nghe và gõ',
        icon: Icons.hearing,
        onTap: () => onOpenRoute('/quiz/listen'),
      ),
      (
        label: 'Luyện phát âm',
        icon: Icons.record_voice_over_outlined,
        onTap: () => onOpenRoute('/pronunciation'),
      ),
      (
        label: 'Thống kê',
        icon: Icons.bar_chart_outlined,
        onTap: () => context.push('/stats'),
      ),
      (
        label: 'Từ yếu',
        icon: Icons.trending_down,
        onTap: () => context.push('/weak'),
      ),
    ];

    return Container(
      key: const Key('tempToolsSection'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Luyện tập', style: textTheme.titleMedium),
          SizedBox(height: UiConstants.practiceGridSpacing),
          // Xếp từng cặp ô vào một Row để hai ô cùng hàng LUÔN cao bằng nhau
          // (Wrap không đảm bảo chiều cao đồng đều khi một nhãn xuống dòng).
          // Không dùng childAspectRatio/mainAxisExtent cố định — chiều cao tự
          // tăng theo nội dung, tối thiểu 56.
          for (var i = 0; i < items.length; i += 2) ...[
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _ToolTile(
                      key: Key('toolTile_${items[i].label}'),
                      label: items[i].label,
                      icon: items[i].icon,
                      onTap: items[i].onTap,
                    ),
                  ),
                  SizedBox(width: UiConstants.practiceGridSpacing),
                  if (i + 1 < items.length)
                    Expanded(
                      child: _ToolTile(
                        key: Key('toolTile_${items[i + 1].label}'),
                        label: items[i + 1].label,
                        icon: items[i + 1].icon,
                        onTap: items[i + 1].onTap,
                      ),
                    )
                  else
                    const Expanded(child: SizedBox.shrink()),
                ],
              ),
            ),
            if (i + 2 < items.length)
              SizedBox(height: UiConstants.practiceGridSpacing),
          ],
        ],
      ),
    );
  }
}

/// Một ô trong lưới Luyện tập: thẻ ngang (icon Material + nhãn), chiều cao tối
/// thiểu 56, tự cao thêm khi nhãn xuống dòng (không cắt nhãn, không tràn).
class _ToolTile extends StatelessWidget {
  const _ToolTile({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: scheme.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(UiConstants.practiceTileBorderRadius),
      child: InkWell(
        borderRadius: BorderRadius.circular(UiConstants.practiceTileBorderRadius),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(
            minHeight: UiConstants.practiceTileMinHeight,
          ),
          padding: const EdgeInsets.all(UiConstants.practiceTilePadding),
          decoration: BoxDecoration(
            border: Border.all(color: scheme.outlineVariant),
            borderRadius:
                BorderRadius.circular(UiConstants.practiceTileBorderRadius),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: UiConstants.practiceTileIconSize,
                color: scheme.primary,
              ),
              SizedBox(width: UiConstants.practiceTileContentGap),
              Expanded(
                child: Text(
                  label,
                  style: textTheme.bodyLarge,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeBottomNav extends StatelessWidget {
  const _HomeBottomNav({required this.onSelected});

  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return AppBottomNav(
      items: kAppBottomNavItems,
      currentIndex: 0,
      onDestinationSelected: onSelected,
    );
  }
}