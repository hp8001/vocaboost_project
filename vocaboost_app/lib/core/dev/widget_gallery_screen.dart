import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../widgets/app_bottom_nav.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';
import '../widgets/app_chip.dart';
import '../widgets/app_progress_bar.dart';
import '../widgets/app_text_field.dart';
import '../widgets/app_top_bar.dart';
import '../widgets/placeholder_image.dart';
import '../widgets/status_chip.dart';

/// Màn hình dev-only (route /dev/gallery) hiển thị mọi widget core ở mọi
/// trạng thái để đối chiếu trực quan với wireframe HTML.
/// Chỉ được đăng ký trong router khi kDebugMode.
class WidgetGalleryScreen extends StatelessWidget {
  const WidgetGalleryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final onv = scheme.onSurfaceVariant;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(
              title: 'Widget Gallery',
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                color: onv,
                onPressed: () => context.pop(),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  const _SectionHeader('Typography'),
                  const _TypographySection(),
                  const _SectionHeader('AppButton'),
                  _SampleTile(
                    label: 'filled',
                    child: AppButton(label: 'Đăng nhập', expanded: true),
                  ),
                  _SampleTile(
                    label: 'outlined',
                    child: AppButton(
                      label: 'Chọn biểu tượng',
                      variant: AppButtonVariant.outlined,
                      expanded: true,
                    ),
                  ),
                  _SampleTile(
                    label: 'text',
                    child: AppButton(
                      label: 'Quên mật khẩu?',
                      variant: AppButtonVariant.text,
                    ),
                  ),
                  _SampleTile(
                    label: 'danger (outlined error)',
                    child: AppButton(
                      label: 'Xóa tài khoản',
                      variant: AppButtonVariant.danger,
                      expanded: true,
                    ),
                  ),
                  _SampleTile(
                    label: 'filled + icon',
                    child: AppButton(
                      label: 'Đăng nhập',
                      icon: const Icon(Icons.login, size: 20, color: Colors.white),
                      expanded: true,
                    ),
                  ),
                  _SampleTile(
                    label: 'disabled',
                    child: AppButton(label: 'Không thể bấm', expanded: true),
                  ),
                  const _SectionHeader('AppTextField'),
                  const _AppTextFieldSection(),
                  const _SectionHeader('AppCard'),
                  _SampleTile(
                    label: 'card basic (padding 16)',
                    child: AppCard(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'Nội dung thẻ',
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                    ),
                  ),
                  _SampleTile(
                    label: 'card + tiến độ',
                    child: AppCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Cùng mẫu với vocab_list_screen: Wrap để không tràn phải
                          // ở cỡ chữ lớn; spacing 12 khi cùng hàng.
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 12,
                            runSpacing: 4,
                            children: [
                              Text(
                                'Đã thuần thục 2/10 từ',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              Text(
                                '80% hoàn thành',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(color: onv),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          const AppProgressBar(value: 0.8),
                        ],
                      ),
                    ),
                  ),
                  const _SectionHeader('AppProgressBar'),
                  const _SampleTile(label: 'value 0.3', child: AppProgressBar(value: 0.3)),
                  const _SampleTile(label: 'value 0.8', child: AppProgressBar(value: 0.8)),
                  const _SampleTile(label: 'value 1.0', child: AppProgressBar(value: 1.0)),
                  const _SampleTile(
                    label: 'không có chấm cuối',
                    child: AppProgressBar(value: 0.6, showEndDot: false),
                  ),
                  const _SectionHeader('AppChip'),
                  Row(
                    children: const [
                      AppChip(label: 'Tất cả', selected: true),
                      SizedBox(width: 8),
                      AppChip(label: 'Mới'),
                      SizedBox(width: 8),
                      AppChip(label: 'Đang học'),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _SampleTile(
                    label: 'chip có icon',
                    child: AppChip(
                      label: 'Gia đình',
                      icon: const Icon(Icons.label_outlined, size: 16),
                    ),
                  ),
                  const _SectionHeader('StatusChip'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: const [
                      StatusChip(type: StatusChipType.success, label: 'Hoạt động'),
                      StatusChip(type: StatusChipType.warning, label: 'Khó'),
                      StatusChip(type: StatusChipType.error, label: 'Lỗi'),
                      StatusChip(type: StatusChipType.info, label: 'Đang học'),
                    ],
                  ),
                  const _SectionHeader('AppTopBar'),
                  _SampleTile(
                    label: 'top bar — có leading',
                    child: SizedBox(
                      width: double.infinity,
                      child: AppTopBar(
                        title: 'Chủ đề',
                        leading: IconButton(
                          icon: const Icon(Icons.arrow_back),
                          color: onv,
                          onPressed: () {},
                        ),
                      ),
                    ),
                  ),
                  _SampleTile(
                    label: 'top bar — có trailing avatar',
                    child: SizedBox(
                      width: double.infinity,
                      child: AppTopBar(
                        title: 'Xin chào, Minh',
                        trailing: const PlaceholderImage(
                          size: 32,
                          shape: BoxShape.circle,
                          icon: Icons.person,
                          iconSize: 16,
                        ),
                      ),
                    ),
                  ),
                  const _SectionHeader('AppBottomNav'),
                  const _BottomNavDemo(),
                  const _SectionHeader('PlaceholderImage'),
                  Row(
                    children: const [
                      PlaceholderImage(size: 48),
                      SizedBox(width: 12),
                      PlaceholderImage(
                        size: 40,
                        shape: BoxShape.circle,
                        icon: Icons.person,
                      ),
                      SizedBox(width: 12),
                      PlaceholderImage(
                        size: 96,
                        borderRadius: 24,
                        icon: Icons.image_outlined,
                        iconSize: 48,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 12),
      child: Text(title, style: Theme.of(context).textTheme.headlineSmall),
    );
  }
}

class _SampleTile extends StatelessWidget {
  const _SampleTile({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

class _TypographySection extends StatelessWidget {
  const _TypographySection();

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    final rows = <(String, TextStyle?, String)>[
      ('headlineSmall', tt.headlineSmall, '.hs · 24/32 w400 ls0'),
      ('titleLarge', tt.titleLarge, '.tl · 22/28 w400 ls0'),
      ('titleMedium', tt.titleMedium, '.tm · 16/24 w500 ls.15'),
      ('bodyLarge', tt.bodyLarge, '.bl · 16/24 w400 ls.5'),
      ('bodyMedium', tt.bodyMedium, '.bm · 14/20 w400 ls.25'),
      ('bodySmall', tt.bodySmall, '.bs · 12/16 w400 ls.4'),
      ('labelLarge', tt.labelLarge, '.ll · 14/20 w500 ls.1'),
      ('labelMedium', tt.labelMedium, '.lm · 12/16 w500 ls.5'),
      ('titleSmall (.tt)', tt.titleSmall, '.tt · 14/20 w500 ls.1'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (name, style, cssInfo) in rows) ...[
          Text(
            name,
            style: tt.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 2),
          Text('VocaBoost — Aa Zz 0123', style: style),
          Text(cssInfo, style: tt.bodySmall?.copyWith(color: scheme.outline)),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

class _AppTextFieldSection extends StatelessWidget {
  const _AppTextFieldSection();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SampleTile(
          label: 'default',
          child: AppTextField(label: 'Email', initialValue: 'ten@example.com'),
        ),
        _SampleTile(
          label: 'obscure + toggle ẩn/hiện',
          child: AppTextField(
            label: 'Mật khẩu',
            obscureText: true,
            initialValue: '••••••••',
            obscureToggleEnabled: true,
          ),
        ),
        _SampleTile(
          label: 'trailing icon tĩnh',
          child: AppTextField(
            label: 'Tìm kiếm',
            trailingIcon:
                Icon(Icons.search, size: 24, color: scheme.onSurfaceVariant),
          ),
        ),
        const _SampleTile(
          label: 'helper',
          child: AppTextField(
            label: 'Email',
            helperText: 'Chúng tôi sẽ không chia sẻ email của bạn.',
          ),
        ),
        const _SampleTile(
          label: 'error',
          child: AppTextField(
            label: 'Mật khẩu',
            errorText: 'Email hoặc mật khẩu không đúng.',
          ),
        ),
      ],
    );
  }
}

class _BottomNavDemo extends StatefulWidget {
  const _BottomNavDemo();

  @override
  State<_BottomNavDemo> createState() => _BottomNavDemoState();
}

class _BottomNavDemoState extends State<_BottomNavDemo> {
  int _index = 0;

  static const _items = [
    AppBottomNavItem(label: 'Trang chủ', icon: Icons.home_outlined, selectedIcon: Icons.home),
    AppBottomNavItem(label: 'Chủ đề', icon: Icons.grid_view_outlined, selectedIcon: Icons.grid_view),
    AppBottomNavItem(label: 'Ôn tập', icon: Icons.autorenew),
    AppBottomNavItem(label: 'Xếp hạng', icon: Icons.emoji_events_outlined, selectedIcon: Icons.emoji_events),
    AppBottomNavItem(label: 'Hồ sơ', icon: Icons.person_outline, selectedIcon: Icons.person),
  ];

  @override
  Widget build(BuildContext context) {
    return AppBottomNav(
      items: _items,
      currentIndex: _index,
      onDestinationSelected: (i) => setState(() => _index = i),
    );
  }
}
