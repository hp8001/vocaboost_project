import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:go_router/go_router.dart';
import '../../features/auth/presentation/screens/splash_screen.dart';
import '../dev/widget_gallery_screen.dart';

abstract final class AppRouter {
  static final GoRouter router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const SplashScreen(),
      ),
      // Màn hình dev-only: bị loại bỏ hoàn toàn ở bản release
      // (kDebugMode là hằng compile-time).
      if (kDebugMode)
        GoRoute(
          path: '/dev/gallery',
          builder: (_, _) => const WidgetGalleryScreen(),
        ),
    ],
  );
}