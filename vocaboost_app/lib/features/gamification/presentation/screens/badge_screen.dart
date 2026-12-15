import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/router/navigation_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_progress_bar.dart';
import '../../../../core/widgets/app_top_bar.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../domain/badge_definition.dart';
import '../../domain/badge_shelf_builder.dart';
import '../providers/badge_providers.dart';
import '../widgets/badge_dialogs.dart';

/// L09 — Màn Huy hiệu: lưới 3 cột các huy hiệu (badges_master) + hộp thoại
/// "Huy hiệu mới!" cho các huy hiệu chưa được thông báo. Không có thanh điều
/// hướng đáy (đúng L09).
class BadgeScreen extends ConsumerStatefulWidget {
  const BadgeScreen({super.key});

  @override
  ConsumerState<BadgeScreen> createState() => _BadgeScreenState();
}

class _BadgeScreenState extends ConsumerState<BadgeScreen> {
  /// Các huy hiệu đã hiện hộp thoại trong lần mở màn này (bộ nhớ) — tránh
  /// hiện lặp khi kéo để làm mới.
  final Set<String> _shownPending = {};
  bool _dialogRunning = false;

  static Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(badgeShelfProvider);
    try {
      await ref.read(badgeShelfProvider.future);
    } catch (_) {
      // Best-effort: lỗi được hiển thị ở view.
    }
  }

  @override
  void initState() {
    super.initState();
    // P11-2b: mỗi lần mở màn Huy hiệu phải dùng dữ liệu TƯƠI (không dùng bản
    // cache do màn khác giữ, vd. Hồ sơ watch badgeShelfProvider). Invalidate +
    // await future được gọi BÊN TRONG addPostFrameCallback (không gọi trực tiếp
    // trong initState để tránh markNeedsBuild giữa lúc build).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _setupAndMaybeShowUnlockDialogs();
    });
  }

  Future<void> _setupAndMaybeShowUnlockDialogs() async {
    if (!mounted || _dialogRunning) return;
    ref.invalidate(badgeShelfProvider);
    AsyncValue<BadgeShelfData> fresh;
    try {
      fresh = AsyncValue.data(await ref.read(badgeShelfProvider.future));
    } catch (e, st) {
      fresh = AsyncValue.error(e, st);
    }
    if (!mounted || _dialogRunning) return;
    final data = fresh.value;
    if (data == null || data.hasError || data.pending.isEmpty) return;
    final uid = ref.read(authStateProvider).value;
    if (uid == null) return;
    final toShow =
        data.pending.where((b) => !_shownPending.contains(b.id)).toList();
    if (toShow.isEmpty) return;
    _dialogRunning = true;
    await _runUnlockSequence(uid, toShow);
  }

  void _maybeShowUnlockDialogs() {
    if (!mounted || _dialogRunning) return;
    final data = ref.read(badgeShelfProvider).value;
    if (data == null || data.hasError || data.pending.isEmpty) return;
    final uid = ref.read(authStateProvider).value;
    if (uid == null) return;

    final toShow =
        data.pending.where((b) => !_shownPending.contains(b.id)).toList();
    if (toShow.isEmpty) return;

    _dialogRunning = true;
    _runUnlockSequence(uid, toShow);
  }

  Future<void> _runUnlockSequence(String uid, List<BadgeDefinition> toShow) async {
    final repo = ref.read(userBadgeShelfRepositoryProvider);
    for (final badge in toShow) {
      if (!mounted) break; // màn bị hủy → ngừng các hộp thoại còn lại.
      await showDialog<void>(
        context: context,
        barrierDismissible: true,
        builder: (_) => BadgeUnlockDialog(badge: badge),
      );
      if (!mounted) break; // màn đã hủy → không ghi gì.
      _shownPending.add(badge.id);
      // Người dùng đã thấy hộp thoại (đóng bằng bất kỳ cách nào) → đánh dấu
      // notified; lỗi ghi bỏ qua im lặng (lần mở sau có thể hiện lại).
      try {
        await repo.markNotified(uid, [badge.id]);
      } catch (_) {}
      if (!mounted) break;
    }
    _dialogRunning = false;
    // P11-2b: sau khi markNotified xong, provider phải phản ánh trạng thái mới
    // (pending trống) để quay lại Hồ sơ không còn dữ liệu cũ; phụ đề "Đã đạt
    // x/y" không đổi vì earned/total không thay đổi.
    if (mounted) ref.invalidate(badgeShelfProvider);
  }

  @override
  Widget build(BuildContext context) {
    final dataAsync = ref.watch(badgeShelfProvider);
    final scheme = Theme.of(context).colorScheme;

    ref.listen(badgeShelfProvider, (previous, next) {
      if (next.hasValue && !next.isLoading && mounted) {
        _maybeShowUnlockDialogs();
      }
    });

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(
              title: 'Huy hiệu',
              leading: IconButton(
                tooltip: 'Quay lại',
                icon: const Icon(Icons.arrow_back),
                color: scheme.onSurfaceVariant,
                onPressed: () => popOrGo(context, '/home'),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => _refresh(ref),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  children: _buildBody(context, dataAsync),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildBody(
    BuildContext context,
    AsyncValue<BadgeShelfData> dataAsync,
  ) {
    final textTheme = Theme.of(context).textTheme;

    if (dataAsync.isLoading) {
      return const [
        SizedBox(
          height: 240,
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }

    final failed = dataAsync.hasError || (dataAsync.value?.hasError ?? false);
    if (failed) {
      return [_ErrorView(onRetry: () => ref.invalidate(badgeShelfProvider))];
    }

    final data = dataAsync.value ?? BadgeShelfData.empty;
    if (data.total == 0) {
      // Master rỗng: không hiện "0/0 huy hiệu".
      return const [_EmptyView()];
    }

    return [
      Text(
        'Đã đạt ${data.earned}/${data.total} huy hiệu',
        key: const Key('badgeProgressSubtitle'),
        style: textTheme.bodyLarge,
      ),
      const SizedBox(height: 8),
      AppProgressBar(
        key: const Key('badgeProgressBar'),
        value: data.earned / data.total, // AppProgressBar tự clamp 0..1
      ),
      const SizedBox(height: 20),
      _BadgeGrid(items: data.items),
    ];
  }
}
class _BadgeGrid extends StatelessWidget {
  const _BadgeGrid({required this.items});

  final List<BadgeShelfItem> items;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var start = 0; start < items.length; start += 3) {
      final end = (start + 3) < items.length ? start + 3 : items.length;
      final rowChildren = <Widget>[];
      for (var c = 0; c < 3; c++) {
        if (c > 0) rowChildren.add(const SizedBox(width: 16));
        if (start + c < end) {
          rowChildren.add(Expanded(child: _BadgeTile(item: items[start + c])));
        } else {
          rowChildren.add(const Expanded(child: SizedBox.shrink()));
        }
      }
      rows.add(Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: rowChildren,
      ));
      rows.add(const SizedBox(height: 16));
    }
    return Column(children: rows);
  }
}

class _BadgeTile extends StatelessWidget {
  const _BadgeTile({required this.item});

  final BadgeShelfItem item;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final def = item.definition;

    return InkWell(
      key: Key('badgeTile_${def.id}'),
      borderRadius: BorderRadius.circular(12),
      onTap: () => showBadgeDetailDialog(context, item),
      child: Opacity(
        opacity: item.earned ? 1 : 0.64,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            border: Border.all(color: scheme.outlineVariant),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (item.earned)
                BadgeIcon(
                  icon: def.icon,
                  size: 48,
                  backgroundColor: scheme.primaryContainer,
                  color: scheme.onPrimaryContainer,
                )
              else
                Container(
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.lock_outline,
                    size: 24,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                def.nameVi,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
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
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Center(
        child: Text(
          'Chưa có dữ liệu huy hiệu.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          Text(
            'Không thể tải huy hiệu.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          AppButton(
            label: 'Thử lại',
            variant: AppButtonVariant.outlined,
            onPressed: onRetry,
          ),
        ],
      ),
    );
  }
}

