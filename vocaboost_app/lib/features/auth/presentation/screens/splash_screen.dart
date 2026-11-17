import 'package:flutter/material.dart';

import '../../../../core/widgets/placeholder_image.dart';

/// L10 Splash — logo + thương hiệu + spinner + trạng thái kiểm tra.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const PlaceholderImage(
                size: 96,
                borderRadius: 24,
                icon: Icons.image_outlined,
                iconSize: 48,
              ),
              const SizedBox(height: 16),
              Text(
                'VocaBoost',
                style: theme.textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                'Học từ vựng tiếng Anh thông minh',
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 52),
              SizedBox(
                width: 32,
                height: 32,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  backgroundColor: theme.colorScheme.secondaryContainer,
                  valueColor: AlwaysStoppedAnimation(theme.colorScheme.primary),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Đang kiểm tra tài khoản…',
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}