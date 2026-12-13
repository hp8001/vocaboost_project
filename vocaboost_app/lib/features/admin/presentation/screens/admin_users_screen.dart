import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/admin_constants.dart';
import '../../../../core/utils/clock.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/widgets/app_top_bar.dart';
import '../../../../core/widgets/status_chip.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../gamification/domain/level_calculator.dart';
import '../../../gamification/domain/streak_manager.dart';
import '../../domain/admin_user_summary.dart';
import '../../domain/filter_admin_users.dart';
import '../providers/admin_providers.dart';

/// A02 — Màn Người dùng (admin): danh sách + tìm kiếm + chi tiết (bottom sheet)
/// + khóa/mở khóa tài khoản (chỉ đổi isDisabled).
class AdminUsersScreen extends ConsumerStatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  ConsumerState<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends ConsumerState<AdminUsersScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(
              title: 'Người dùng',
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                tooltip: 'Quay lại',
                onPressed: () => context.go('/admin'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: _SearchField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
              ),
            ),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    final usersAsync = ref.watch(adminUsersProvider);
    return usersAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => _UsersErrorView(
        onRetry: () => ref.invalidate(adminUsersProvider),
      ),
      data: _buildData,
    );
  }

  Widget _buildData(List<AdminUserSummary> users) {
    final query = _searchController.text;
    if (users.isEmpty) {
      return const _UsersCenteredMessage('Chưa có người dùng.');
    }
    final filtered = filterAdminUsers(users, query);
    if (filtered.isEmpty) {
      return const _UsersCenteredMessage('Không tìm thấy người dùng phù hợp.');
    }
    final showLimitNotice = users.length >= AdminConstants.userListLimit;
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(adminUsersProvider);
        await ref.read(adminUsersProvider.future);
      },
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: filtered.length + (showLimitNotice ? 1 : 0),
        separatorBuilder: (_, _) =>
            const Divider(height: 1, indent: 72, endIndent: 16),
        itemBuilder: (context, index) {
          if (showLimitNotice && index == filtered.length) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
              child: Text(
                'Hiển thị tối đa ${AdminConstants.userListLimit} tài khoản mới nhất.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            );
          }
          final user = filtered[index];
          return _UserRow(
            user: user,
            onTap: () => _showDetail(user.uid),
          );
        },
      ),
    );
  }

  void _showDetail(String uid) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _UserDetailSheet(uid: uid),
    );
  }
}
class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return TextField(
      key: const Key('userSearchField'),
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Tìm theo tên hoặc email',
        hintStyle: Theme.of(context)
            .textTheme
            .bodyLarge
            ?.copyWith(color: scheme.onSurfaceVariant),
        prefixIcon: Icon(Icons.search, color: scheme.onSurfaceVariant),
        filled: true,
        fillColor: scheme.surfaceContainerHigh,
        contentPadding: EdgeInsets.zero,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(28),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}

class _UserRow extends StatelessWidget {
  const _UserRow({required this.user, required this.onTap});

  final AdminUserSummary user;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final name = user.displayName.isEmpty ? user.email : user.displayName;
    final showEmail = user.email.isNotEmpty && user.email != name;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.person, color: scheme.onPrimaryContainer),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodyLarge,
                  ),
                  if (showEmail) ...[
                    const SizedBox(height: 2),
                    Text(
                      user.email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyMedium
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            StatusChip(
              type: user.isDisabled
                  ? StatusChipType.error
                  : StatusChipType.success,
              label: user.isDisabled ? 'Đã khóa' : 'Hoạt động',
            ),
          ],
        ),
      ),
    );
  }
}
class _UsersCenteredMessage extends StatelessWidget {
  const _UsersCenteredMessage(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
      ),
    );
  }
}

class _UsersErrorView extends StatelessWidget {
  const _UsersErrorView({required this.onRetry});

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
              'Không thể tải danh sách.',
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
class _UserDetailSheet extends ConsumerStatefulWidget {
  const _UserDetailSheet({required this.uid});

  final String uid;

  @override
  ConsumerState<_UserDetailSheet> createState() => _UserDetailSheetState();
}

class _UserDetailSheetState extends ConsumerState<_UserDetailSheet> {
  bool _busy = false;

  /// Luôn đọc phần tử theo uid từ provider (không giữ bản chụp cũ) để công tắc
  /// phản ánh đúng trạng thái sau khi cập nhật / hoàn lại.
  AdminUserSummary? get _user {
    final users = ref.watch(adminUsersProvider).value;
    if (users == null) return null;
    for (final u in users) {
      if (u.uid == widget.uid) return u;
    }
    return null;
  }

  Future<void> _toggle(bool value) async {
    setState(() => _busy = true);
    final result = await ref
        .read(adminUsersProvider.notifier)
        .setDisabled(uid: widget.uid, disabled: value);
    if (!mounted) return;
    setState(() => _busy = false);
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            switch (result) {
              AdminToggleResult.success => value
                  ? 'Đã khóa tài khoản.'
                  : 'Đã mở khóa tài khoản.',
              AdminToggleResult.timeout => 'Chưa nhận được xác nhận từ máy chủ. '
                  'Hãy kiểm tra kết nối rồi tải lại danh sách.',
              AdminToggleResult.error => 'Không thể cập nhật. Vui lòng thử lại.',
            },
          ),
        ),
      );
  }
  @override
  Widget build(BuildContext context) {
    final user = _user;
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
        child: SingleChildScrollView(
          child: user == null
              ? const SizedBox(
                  height: 120,
                  child: Center(child: CircularProgressIndicator()),
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: scheme.primaryContainer,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.person,
                          size: 32,
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      user.displayName.isEmpty ? user.email : user.displayName,
                      textAlign: TextAlign.center,
                      style: textTheme.titleMedium,
                    ),
                    if (user.email.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        user.email,
                        textAlign: TextAlign.center,
                        style: textTheme.bodyMedium
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                    const SizedBox(height: 16),
                    _DetailRow(
                      label: 'Vai trò',
                      value: user.role == 'admin'
                          ? 'Quản trị viên'
                          : 'Học viên',
                    ),
                    _DetailRow(
                      label: 'Cấp độ',
                      value: '${const LevelCalculator().progressFor(user.totalXP).level}',
                    ),
                    _DetailRow(label: 'Tổng XP', value: '${user.totalXP}'),
                    _DetailRow(
                      label: 'Chuỗi ngày học',
                      value: '${const StreakManager().effectiveStreak(
                        lastStudyDate: user.lastStudyDate,
                        currentStreak: user.currentStreak,
                        now: ref.read(nowProvider)(),
                      )} ngày',
                    ),
                    _DetailRow(
                      label: 'Học gần nhất',
                      value: user.lastStudyDate == null
                          ? 'Chưa học'
                          : formatVietnamDate(user.lastStudyDate!),
                    ),
                    const SizedBox(height: 8),
                    _buildToggleSection(user, scheme, textTheme),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Đóng'),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
  Widget _buildToggleSection(
    AdminUserSummary user,
    ColorScheme scheme,
    TextTheme textTheme,
  ) {
    // watch (thay vì read) để rebuild khi auth state đến muộn (stream async):
    // nếu uid hiện tại chưa có, không được vô tình cho khóa tài khoản của
    // chính mình.
    final canToggle =
        user.role != 'admin' && user.uid != ref.watch(authStateProvider).value;
    if (!canToggle) {
      return Text(
        'Không thể khóa tài khoản quản trị.',
        style: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
      );
    }
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Khóa tài khoản', style: textTheme.bodyLarge),
              const SizedBox(height: 2),
              Text(
                'Người dùng bị khóa sẽ không đăng nhập được.',
                style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
        Switch(
          value: user.isDisabled,
          onChanged: _busy ? null : _toggle,
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(width: 16),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}





