import 'package:flutter/material.dart';

class AppBottomNavItem {
  const AppBottomNavItem({required this.label, required this.icon, this.selectedIcon});

  final String label;
  final IconData icon;
  final IconData? selectedIcon;
}

/// Danh sách 5 tab dùng chung (Home L02 + TopicList L03).
const List<AppBottomNavItem> kAppBottomNavItems = [
  AppBottomNavItem(
    label: 'Trang chủ',
    icon: Icons.home_outlined,
    selectedIcon: Icons.home,
  ),
  AppBottomNavItem(
    label: 'Chủ đề',
    icon: Icons.grid_view_outlined,
    selectedIcon: Icons.grid_view,
  ),
  AppBottomNavItem(label: 'Ôn tập', icon: Icons.autorenew),
  AppBottomNavItem(
    label: 'Xếp hạng',
    icon: Icons.emoji_events_outlined,
    selectedIcon: Icons.emoji_events,
  ),
  AppBottomNavItem(
    label: 'Hồ sơ',
    icon: Icons.person_outline,
    selectedIcon: Icons.person,
  ),
];

/// Thanh điều hướng đáy theo L08:
/// - Cao 64, nền `--sc` (surfaceContainer).
/// - Mỗi tab là cột flex 1: icon 24 + label lm (cách 2px), top 6.
/// - Tab đang chọn: pill 56×32 bo 16 nền `--secc`, icon `--onsecc`,
///   label `--on` + w700; tab thường: icon/label `--onv`.
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onDestinationSelected,
  });

  final List<AppBottomNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      height: 64,
      color: scheme.surfaceContainer,
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++)
            Expanded(
              child: _NavTab(
                item: items[i],
                selected: i == currentIndex,
                onTap: () => onDestinationSelected(i),
                scheme: scheme,
                textTheme: textTheme,
              ),
            ),
        ],
      ),
    );
  }
}

class _NavTab extends StatelessWidget {
  const _NavTab({
    required this.item,
    required this.selected,
    required this.onTap,
    required this.scheme,
    required this.textTheme,
  });

  final AppBottomNavItem item;
  final bool selected;
  final VoidCallback onTap;
  final ColorScheme scheme;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    final iconColor = selected ? scheme.onSecondaryContainer : scheme.onSurfaceVariant;
    final labelColor = selected ? scheme.onSurface : scheme.onSurfaceVariant;

    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
          const SizedBox(height: 6),
          Container(
            width: 56,
            height: 32,
            decoration: BoxDecoration(
              color: selected ? scheme.secondaryContainer : Colors.transparent,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              selected ? (item.selectedIcon ?? item.icon) : item.icon,
              size: 24,
              color: iconColor,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            item.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.labelMedium?.copyWith(
              color: labelColor,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
