import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/profile_constants.dart';
import '../../../../core/constants/reminder_constants.dart';
import '../../../../core/utils/clock.dart';
import '../../../../core/widgets/app_bottom_nav.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_top_bar.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../gamification/domain/level_calculator.dart';
import '../../../gamification/domain/reminder_coordinator.dart';
import '../../../gamification/domain/streak_manager.dart';
import '../../../gamification/presentation/providers/badge_providers.dart';
import '../../../gamification/presentation/providers/reminder_lifecycle_controller.dart';
import '../../../gamification/presentation/providers/reminder_providers.dart';
import '../../domain/daily_goal_options.dart';
import '../../domain/user_profile.dart';
import '../providers/profile_settings_providers.dart';
import '../widgets/user_avatar.dart';

/// L18 — Màn Hồ sơ (tab 'Hồ sơ' của thanh điều hướng dưới).
///
/// Gồm: avatar + tên/email, thống kê tóm tắt (cấp độ, XP, chuỗi, từ đã học),
/// cài đặt (tên hiển thị, mục tiêu ngày, nhắc học, gửi thông báo thử),
/// thành tích (huy hiệu) và đăng xuất. Material 3, tiếng Việt, cuộn được.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen>
    with WidgetsBindingObserver {
  bool _signingOut = false;
  bool _reminderBusy = false;

  /// Giá trị thanh trượt mục tiêu đang kéo (null = bám theo hồ sơ).
  int? _dailyGoalValue;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Làm mới công tắc nhắc học khi app quay lại foreground (người dùng có thể
  /// đã bật/tắt quyền trong Cài đặt hệ thống).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.invalidate(reminderToggleEnabledProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(currentUserProfileProvider);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const AppTopBar(title: 'Hồ sơ'),
            Expanded(child: _buildBody(context, profileAsync)),
            const _ProfileBottomNav(),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, AsyncValue<UserProfile?> profileAsync) {
    // Khi đã xác nhận đăng xuất: hiện vòng quay tải thay toàn bộ nội dung
    // (chống nháy 'Chưa có hồ sơ.' trước khi router chuyển trang).
    if (_signingOut) {
      return const Center(child: CircularProgressIndicator());
    }

    if (profileAsync.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final profile = profileAsync.value;
    if (profileAsync.hasError) {
      return _ErrorView(
        onRetry: () => ref.invalidate(currentUserProfileProvider),
      );
    }

    if (profile == null) {
      return const _EmptyView();
    }

    final now = ref.watch(nowProvider)();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ProfileHeader(profile: profile),
          const SizedBox(height: 20),
          _StatsSection(profile: profile, now: now),
          const SizedBox(height: 24),
          Text('Cài đặt', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          _buildSettingsSection(profile),
          const SizedBox(height: 24),
          Text('Thành tích', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          _buildBadgesRow(),
          const SizedBox(height: 24),
          _buildSignOutRow(),
        ],
      ),
    );
  }

  Widget _buildSettingsSection(UserProfile profile) {
    return AppCard(
      child: Column(
        children: [
          _ProfileRow(
            key: const Key('editNameTile'),
            icon: Icons.badge_outlined,
            title: 'Tên hiển thị',
            subtitle: profile.displayName,
            onTap: () => _editName(profile),
          ),
          const Divider(height: 1),
          _buildDailyGoalRow(profile),
          const Divider(height: 1),
          _buildReminderRow(),
          const Divider(height: 1),
          _buildTestReminderRow(),
        ],
      ),
    );
  }

  // ── Tên hiển thị ──────────────────────────────────────────────

  Future<void> _editName(UserProfile profile) async {
    final result = await showDialog<ProfileSaveResult>(
      context: context,
      builder: (_) => _EditNameDialog(initialName: profile.displayName),
    );
    if (!mounted || result == null) return;
    _showSaveResult(result);
  }

  // ── Mục tiêu ngày ─────────────────────────────────────────────

  Widget _buildDailyGoalRow(UserProfile profile) {
    final min = ProfileConstants.dailyGoalMin;
    final max = ProfileConstants.dailyGoalMax;
    final step = ProfileConstants.dailyGoalStep;
    final divisions = (max - min) ~/ step;
    final value = _dailyGoalValue ?? DailyGoalOptions.snap(profile.dailyGoal);
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.calendar_today_outlined, size: 20, color: scheme.onSurfaceVariant),
              const SizedBox(width: 12),
              Expanded(child: Text('Mục tiêu mỗi ngày', style: textTheme.bodyLarge)),
              Text(
                '$value từ mới/ngày',
                key: const Key('dailyGoalLabel'),
                style: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
          Slider(
            key: const Key('dailyGoalSlider'),
            value: value.toDouble(),
            min: min.toDouble(),
            max: max.toDouble(),
            divisions: divisions,
            label: '$value từ mới/ngày',
            onChanged: (v) => setState(() => _dailyGoalValue = v.round()),
            onChangeEnd: (v) => _saveDailyGoal(v.round()),
          ),
        ],
      ),
    );
  }

  Future<void> _saveDailyGoal(int goal) async {
    final result =
        await ref.read(profileSettingsControllerProvider).saveDailyGoal(goal);
    if (!mounted) return;
    if (result is ProfileSaveFailed) {
      // Lưu thất bại → thanh trượt quay về giá trị của hồ sơ.
      setState(() => _dailyGoalValue = null);
    }
    _showSaveResult(result);
  }

  // ── Nhắc học ──────────────────────────────────────────────────

  Widget _buildReminderRow() {
    final toggleAsync = ref.watch(reminderToggleEnabledProvider);
    final toggleEnabled = toggleAsync.value ?? false;
    final busy = _reminderBusy || toggleAsync.isLoading;

    return Material(
      color: Colors.transparent,
      child: SwitchListTile(
        key: const Key('reminderSwitch'),
        secondary: Icon(
          Icons.notifications_outlined,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        title: const Text('Nhắc học'),
        subtitle: const Text('Nhắc ôn từ và giữ chuỗi học mỗi ngày'),
        value: toggleEnabled,
        onChanged: busy ? null : (value) => _onReminderChanged(value),
      ),
    );
  }

  Future<void> _onReminderChanged(bool value) async {
    if (_reminderBusy) return;
    _reminderBusy = true;
    try {
      final controller = ref.read(reminderLifecycleControllerProvider);
      if (value) {
        final outcome = await controller.enableReminders();
        if (!mounted) return;
        if (outcome == ReminderEnableOutcome.permissionDenied) {
          await showDialog<void>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Cần bật thông báo'),
              content: const Text(
                'Hãy bật thông báo cho VocaBoost trong Cài đặt → '
                'Ứng dụng → VocaBoost → Thông báo.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Đóng'),
                ),
              ],
            ),
          );
        }
      } else {
        await controller.disableReminders();
      }
    } finally {
      _reminderBusy = false;
      ref.invalidate(reminderToggleEnabledProvider);
    }
  }

  // ── Gửi thông báo thử (chuyển từ Home, giữ nguyên hành vi) ────

  Widget _buildTestReminderRow() {
    return _ProfileRow(
      key: const Key('testReminderRow'),
      icon: Icons.notifications_active_outlined,
      title: 'Gửi thông báo thử',
      onTap: _sendTestReminder,
    );
  }

  Future<void> _sendTestReminder() async {
    try {
      final outcome = await ref
          .read(reminderLifecycleControllerProvider)
          .showTestIn(ReminderConstants.testReminderDelay);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              outcome == ReminderTestOutcome.scheduled
                  ? 'Đã đặt thông báo thử, sẽ hiện sau khoảng 10 giây '
                      '(có thể trễ vài phút).'
                  : 'Chưa có quyền nhận thông báo.',
            ),
          ),
        );
    } catch (_) {
      // Best-effort: không làm sập Hồ sơ.
    }
  }

  // ── Huy hiệu ──────────────────────────────────────────────────

  Widget _buildBadgesRow() {
    final badgesAsync = ref.watch(badgeShelfProvider);
    String? subtitle;
    final data = badgesAsync.value;
    if (badgesAsync.hasValue && data != null && !data.hasError && data.total > 0) {
      subtitle = 'Đã đạt ${data.earned}/${data.total} huy hiệu';
    }

    return AppCard(
      child: _ProfileRow(
        key: const Key('badgesRow'),
        icon: Icons.emoji_events_outlined,
        title: 'Huy hiệu',
        subtitle: subtitle,
        onTap: () => context.push('/badges'),
      ),
    );
  }

  // ── Đăng xuất ─────────────────────────────────────────────────

  Widget _buildSignOutRow() {
    final scheme = Theme.of(context).colorScheme;
    return _ProfileRow(
      key: const Key('signOutTile'),
      icon: Icons.logout,
      title: 'Đăng xuất',
      titleColor: scheme.error,
      iconColor: scheme.error,
      onTap: _confirmSignOut,
    );
  }

  Future<void> _confirmSignOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Đăng xuất?'),
        content: const Text('Bạn sẽ cần đăng nhập lại để tiếp tục học.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Đăng xuất'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _signingOut = true);
    try {
      await ref.read(authControllerProvider.notifier).signOut();
      // Router tự đưa về màn đăng nhập khi authState → null.
    } catch (_) {
      if (!mounted) return;
      setState(() => _signingOut = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Không thể đăng xuất. Vui lòng thử lại.')),
        );
    }
  }

  // ── SnackBar kết quả lưu ──────────────────────────────────────

  void _showSaveResult(ProfileSaveResult result) {
    final String message;
    if (result is ProfileSaveSuccess) {
      message = 'Đã lưu.';
    } else if (result is ProfileSavePendingSync) {
      message = 'Đã lưu trên máy, sẽ đồng bộ khi có mạng.';
    } else if (result is ProfileSaveFailed) {
      message = 'Không thể lưu. Vui lòng thử lại.';
    } else {
      return; // ProfileSaveInvalid được hiển thị ngay trong hộp thoại.
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

// ── Header: avatar + tên + email ─────────────────────────────────

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      children: [
        UserAvatar(
          displayName: profile.displayName,
          uid: profile.uid,
          photoUrl: profile.photoUrl,
          radius: 40,
        ),
        const SizedBox(height: 12),
        Text(
          profile.displayName,
          textAlign: TextAlign.center,
          style: textTheme.headlineSmall,
        ),
        const SizedBox(height: 4),
        Text(
          profile.email,
          textAlign: TextAlign.center,
          style: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

// ── Thống kê tóm tắt ────────────────────────────────────────────

class _StatsSection extends StatelessWidget {
  const _StatsSection({required this.profile, required this.now});

  final UserProfile profile;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final streak = const StreakManager().effectiveStreak(
      lastStudyDate: profile.lastStudyDate,
      currentStreak: profile.currentStreak,
      now: now,
    );
    final lp = const LevelCalculator().progressFor(profile.totalXP);

    final stats = <({String label, String value, String? sub})>[
      (label: 'Cấp độ', value: '${lp.level}', sub: lp.label),
      (label: 'Tổng XP', value: '${profile.totalXP}', sub: null),
      (label: 'Chuỗi hiện tại', value: '$streak ngày', sub: null),
      (label: 'Chuỗi dài nhất', value: '${profile.longestStreak} ngày', sub: null),
      (label: 'Từ đã học', value: '${profile.totalWordsLearned}', sub: null),
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final stat in stats)
          SizedBox(
            width: (MediaQuery.sizeOf(context).width - 32 - 8) / 2,
            child: _StatTile(label: stat.label, value: stat.value, sub: stat.sub),
          ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value, this.sub});

  final String label;
  final String value;
  final String? sub;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border.all(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 4),
          Text(value, style: textTheme.titleLarge),
          if (sub != null) ...[
            const SizedBox(height: 2),
            Text(
              sub!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ],
      ),
    );
  }
}

// ── Hàng cài đặt/thành tích dùng chung ──────────────────────────

class _ProfileRow extends StatelessWidget {
  const _ProfileRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.titleColor,
    this.iconColor,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Color? titleColor;
  final Color? iconColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final fg = titleColor ?? scheme.onSurface;
    final iconFg = iconColor ?? scheme.onSurfaceVariant;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 20, color: iconFg),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: textTheme.bodyLarge?.copyWith(color: fg)),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (onTap != null) ...[
              const SizedBox(width: 8),
              Icon(Icons.chevron_right, size: 20, color: scheme.onSurfaceVariant),
            ],
          ],
        ),
      ),
    );
  }
}

// ── Hộp thoại sửa tên hiển thị ──────────────────────────────────

class _EditNameDialog extends ConsumerStatefulWidget {
  const _EditNameDialog({required this.initialName});

  final String initialName;

  @override
  ConsumerState<_EditNameDialog> createState() => _EditNameDialogState();
}

class _EditNameDialogState extends ConsumerState<_EditNameDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initialName);
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final result =
        await ref.read(profileSettingsControllerProvider).saveDisplayName(_controller.text);
    if (!mounted) return;
    if (result is ProfileSaveInvalid) {
      setState(() {
        _saving = false;
        _error = result.message;
      });
      return;
    }
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Sửa tên hiển thị'),
      content: SingleChildScrollView(
        child: TextField(
          key: const Key('editNameField'),
          controller: _controller,
          autofocus: true,
          maxLength: ProfileConstants.displayNameMaxLength,
          decoration: InputDecoration(
            labelText: 'Tên hiển thị',
            errorText: _error,
          ),
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
          onSubmitted: (_) => _save(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving
              ? null
              : () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: const Text('Lưu'),
        ),
      ],
    );
  }
}

// ── Trạng thái lỗi / rỗng ───────────────────────────────────────

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Không thể tải hồ sơ.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            FilledButton.tonal(
              onPressed: onRetry,
              child: const Text('Thử lại'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyView extends StatelessWidget {
  const _EmptyView();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Text(
        'Chưa có hồ sơ.',
        textAlign: TextAlign.center,
        style: theme.textTheme.bodyMedium
            ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      ),
    );
  }
}

// ── Thanh điều hướng dưới (tab Hồ sơ = index 4) ─────────────────

class _ProfileBottomNav extends StatelessWidget {
  const _ProfileBottomNav();

  @override
  Widget build(BuildContext context) {
    return AppBottomNav(
      items: kAppBottomNavItems,
      currentIndex: 4,
      onDestinationSelected: (index) {
        switch (index) {
          case 0:
            context.go('/home');
          case 1:
            context.go('/topics');
          case 2:
            context.push('/review');
          case 3:
            context.go('/leaderboard');
          case 4:
            break; // đang ở Hồ sơ
        }
      },
    );
  }
}
