import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/dev/firebase_smoke_test.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/presentation/providers/auth_providers.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runFirebaseSmokeTest();
  final prefs = await SharedPreferences.getInstance();
  runApp(ProviderScope(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    child: const VocaBoostApp(),
  ));
}

class VocaBoostApp extends ConsumerWidget {
  const VocaBoostApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Theo dõi hồ sơ: tài khoản bị khóa (isDisabled == true) sẽ được tự
    // động đăng xuất + thông báo.
    // Chỉ signOut + thông báo MỘT lần khi chuyển từ không-khóa sang khóa
    // (so previous/next), tránh lặp khi hồ sơ tiếp tục cập nhật khi vẫn
    // đang bị vô hiệu hóa.
    ref.listen(currentUserProfileProvider, (previous, next) {
      final wasDisabled = previous?.value?.isDisabled ?? false;
      final nowDisabled = next.value?.isDisabled ?? false;
      if (!wasDisabled && nowDisabled) {
        unawaited(ref.read(authRepositoryProvider).signOut());
        rootScaffoldMessengerKey.currentState
          ?..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(content: Text('Tài khoản đã bị vô hiệu hóa')),
          );
      }
    });

    return MaterialApp.router(
      title: 'VocaBoost',
      theme: AppTheme.light(),
      routerConfig: ref.watch(goRouterProvider),
      scaffoldMessengerKey: rootScaffoldMessengerKey,
    );
  }
}