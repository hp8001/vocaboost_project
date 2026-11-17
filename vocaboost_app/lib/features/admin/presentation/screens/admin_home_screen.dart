import 'package:flutter/material.dart';

import '../../../../core/widgets/app_top_bar.dart';

/// AdminHome placeholder — chỉ để route /admin hoạt động.
/// Sẽ được thay bằng màn Admin thật ở P6+.
class AdminHomeScreen extends StatelessWidget {
  const AdminHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: const AppTopBar(title: 'Admin'),
      body: Center(
        child: Text(
          'Admin — sẽ hoàn thiện ở các P sau',
          style: theme.textTheme.bodyMedium
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
      ),
    );
  }
}