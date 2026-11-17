import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vocaboost_app/core/theme/app_theme.dart';
import 'package:vocaboost_app/core/widgets/app_bottom_nav.dart';

void main() {
  const items = [
    AppBottomNavItem(label: 'Trang chủ', icon: Icons.home_outlined, selectedIcon: Icons.home),
    AppBottomNavItem(label: 'Chủ đề', icon: Icons.grid_view_outlined, selectedIcon: Icons.grid_view),
    AppBottomNavItem(label: 'Ôn tập', icon: Icons.autorenew),
    AppBottomNavItem(label: 'Xếp hạng', icon: Icons.emoji_events_outlined, selectedIcon: Icons.emoji_events),
    AppBottomNavItem(label: 'Hồ sơ', icon: Icons.person_outline, selectedIcon: Icons.person),
  ];

  Widget build(int index, ValueChanged<int> onSelected) => MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: AppBottomNav(
            items: items,
            currentIndex: index,
            onDestinationSelected: onSelected,
          ),
        ),
      );

  group('AppBottomNav', () {
    testWidgets('renders all five tabs', (tester) async {
      await tester.pumpWidget(build(0, (_) {}));
      for (final label in ['Trang chủ', 'Chủ đề', 'Ôn tập', 'Xếp hạng', 'Hồ sơ']) {
        expect(find.text(label), findsOneWidget);
      }
    });

    testWidgets('reports selected destination', (tester) async {
      int? selected;
      await tester.pumpWidget(build(0, (i) => selected = i));
      await tester.tap(find.text('Chủ đề'));
      expect(selected, 1);
    });

    testWidgets('uses bold label for selected tab', (tester) async {
      await tester.pumpWidget(build(2, (_) {}));
      final selectedText = tester.widget<Text>(find.text('Ôn tập'));
      final unselectedText = tester.widget<Text>(find.text('Chủ đề'));
      expect(selectedText.style?.fontWeight, FontWeight.w700);
      expect(unselectedText.style?.fontWeight, FontWeight.w500);
    });

    testWidgets('shows filled icon for selected tab when provided', (tester) async {
      await tester.pumpWidget(build(0, (_) {}));
      // Tab 0 đang chọn → dùng selectedIcon (filled), không hiện outlined nữa.
      expect(find.byIcon(Icons.home), findsOneWidget);
      expect(find.byIcon(Icons.home_outlined), findsNothing);
    });
  });
}
