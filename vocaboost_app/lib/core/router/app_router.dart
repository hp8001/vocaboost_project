import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/admin/presentation/screens/admin_vocab_form_screen.dart';
import '../../features/admin/presentation/screens/admin_vocab_screen.dart';
import '../../features/admin/presentation/screens/admin_home_screen.dart';
import '../../features/admin/presentation/screens/admin_topic_form_screen.dart';
import '../../features/admin/presentation/screens/admin_topics_screen.dart';
import '../../features/admin/presentation/screens/admin_users_screen.dart';
import '../../features/auth/domain/auth_destination.dart';
import '../../features/auth/presentation/providers/auth_providers.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/onboarding_screen.dart';
import '../../features/auth/presentation/screens/register_screen.dart';
import '../../features/auth/presentation/screens/forgot_password_screen.dart';
import '../../features/auth/presentation/screens/splash_screen.dart';
import '../../features/learning/domain/quiz_engine.dart';
import '../../features/learning/presentation/screens/flashcard_screen.dart';
import '../../features/learning/presentation/screens/home_screen.dart';
import '../../features/learning/presentation/screens/quiz_fill_screen.dart';
import '../../features/learning/presentation/screens/quiz_listening_screen.dart';
import '../../features/learning/presentation/screens/quiz_screen.dart';
import '../../features/gamification/presentation/screens/badge_screen.dart';
import '../../features/gamification/presentation/screens/leaderboard_screen.dart';
import '../../features/learning/presentation/screens/review_screen.dart';
import '../../features/profile/presentation/screens/profile_screen.dart';
import '../../features/pronunciation/presentation/screens/pronunciation_screen.dart';
import '../../features/statistics/presentation/screens/statistics_screen.dart';
import '../../features/statistics/presentation/screens/weak_words_screen.dart';
import '../../features/vocabulary/domain/vocabulary.dart';
import '../../features/vocabulary/presentation/screens/topic_list_screen.dart';
import '../../features/vocabulary/presentation/screens/vocab_detail_screen.dart';
import '../../features/vocabulary/presentation/screens/vocab_list_screen.dart';
import '../dev/widget_gallery_screen.dart';

/// Key dùng chung để hiển thị SnackBar toàn ứng dụng
/// (ví dụ thông báo Tài khoản đã bị vô hiệu hóa).
final rootScaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

/// GoRouter provider — khởi tạo một lần, có redirect theo auth + role.
final goRouterProvider = Provider<GoRouter>((ref) => AppRouter.create(ref));

abstract final class AppRouter {
  static GoRouter create(Ref ref) {
    return GoRouter(
      initialLocation: '/',
      refreshListenable: _RouterRefreshListenable(ref),
      redirect: (context, state) {
        // Tính quyết định từ dữ liệu trực tiếp (read fresh) thay vì dựa vào
        // cache của authRedirectProvider — tránh GoRouter nhận quyết định cũ
        // khi provider dẫn xuất chưa được tính lại trên thiết bị thật.
        //
        // Lưu ý: AsyncValue của Riverpod 3 giữ lại giá trị cũ khi reload/lỗi.
        // Nếu đã CÓ hồ sơ hợp lệ (cùng uid) thì bỏ qua loading/error thoáng qua,
        // không đẩy user ra Splash khi đang ở route sâu.
        final authState = ref.read(authStateProvider);
        final profileAsync = ref.read(currentUserProfileProvider);
        final onboardingSeen = ref.read(onboardingSeenProvider);

        final uid = authState.value;
        final isSignedIn = uid != null;

        // Hồ sơ hợp lệ phải cùng uid hiện tại; giá trị cũ của uid khác
        // (trong lúc chuyển tài khoản) không được tính.
        final profile =
            (isSignedIn && profileAsync.value?.uid == uid) ? profileAsync.value : null;

        ProfileStatus profileStatus;
        if (profile != null) {
          profileStatus = ProfileStatus.ready;
        } else if (isSignedIn && profileAsync.hasError) {
          profileStatus = ProfileStatus.error;
        } else if (isSignedIn && profileAsync.isLoading) {
          profileStatus = ProfileStatus.loading;
        } else {
          profileStatus = ProfileStatus.missing;
        }

        final decision = decideAuthRedirect(
          isLoading: authState.isLoading,
          isSignedIn: isSignedIn,
          onboardingSeen: onboardingSeen,
          profileStatus: profileStatus,
          role: profile?.role,
          isDisabled: profile?.isDisabled,
        );
        final allowed = _allowedPaths(decision.destination);
        if (_isAllowed(state.matchedLocation, allowed)) return null;
        return allowed.first;
      },
      routes: [
        GoRoute(path: '/', builder: (_, _) => const SplashScreen()),
        GoRoute(path: '/onboarding', builder: (_, _) => const OnboardingScreen()),
        GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
        GoRoute(path: '/register', builder: (_, _) => const RegisterScreen()),
        GoRoute(
          path: '/forgot-password',
          builder: (_, state) => ForgotPasswordScreen(
            initialEmail: state.extra is String ? state.extra as String : null,
          ),
        ),
        GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
        GoRoute(path: '/admin', builder: (_, _) => const AdminHomeScreen()),
        GoRoute(path: '/admin/users', builder: (_, _) => const AdminUsersScreen()),
        GoRoute(path: '/admin/topics', builder: (_, _) => const AdminTopicsScreen()),
        GoRoute(path: '/admin/topics/create', builder: (_, _) => const AdminTopicFormScreen()),
        GoRoute(
          path: '/admin/topics/edit/:topicId',
          builder: (context, state) => AdminTopicFormScreen(
            topicId: state.pathParameters['topicId']!,
          ),
        ),
        GoRoute(
          path: '/admin/vocab',
          builder: (_, _) => const AdminVocabScreen(),
        ),
        GoRoute(
          path: '/admin/vocab/create/:topicId',
          builder: (context, state) => AdminVocabFormScreen(
            topicId: state.pathParameters['topicId']!,
          ),
        ),
        GoRoute(
          path: '/admin/vocab/edit/:wordId',
          builder: (context, state) => AdminVocabFormScreen(
            wordId: state.pathParameters['wordId']!,
          ),
        ),
        GoRoute(path: '/topics', builder: (_, _) => const TopicListScreen()),
        GoRoute(
          path: '/topics/:topicId',
          builder: (context, state) =>
              VocabListScreen(topicId: state.pathParameters['topicId']!),
        ),
        GoRoute(
          path: '/topics/:topicId/vocab/:wordId',
          builder: (context, state) => VocabDetailScreen(
            topicId: state.pathParameters['topicId']!,
            wordId: state.pathParameters['wordId']!,
            vocabulary: state.extra as Vocabulary?,
          ),
        ),
        GoRoute(
          path: '/learn/:topicId',
          builder: (context, state) => FlashcardScreen(
            topicId: state.pathParameters['topicId']!,
          ),
        ),
        GoRoute(
          path: '/learn/:topicId/word/:wordId',
          builder: (context, state) => FlashcardScreen(
            topicId: state.pathParameters['topicId']!,
            wordId: state.pathParameters['wordId']!,
          ),
        ),
        GoRoute(
          path: '/review',
          builder: (_, _) => const ReviewScreen(),
        ),
        GoRoute(
          path: '/quiz/mc',
          builder: (_, _) => const QuizScreen(mode: QuizMode.multipleChoice),
        ),
        GoRoute(
          path: '/quiz/fill',
          builder: (_, _) => const QuizFillScreen(),
        ),
        GoRoute(
          path: '/quiz/listen',
          builder: (_, _) => const QuizListeningScreen(),
        ),
        GoRoute(path: '/leaderboard', builder: (_, _) => const LeaderboardScreen()),
        GoRoute(path: '/badges', builder: (_, _) => const BadgeScreen()),
        GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen()),
        GoRoute(path: '/pronunciation', builder: (_, _) => const PronunciationScreen()),
        GoRoute(
          path: '/pronunciation/word/:wordId',
          builder: (context, state) => PronunciationScreen(
            wordId: state.pathParameters['wordId']!,
          ),
        ),
        GoRoute(path: '/stats', builder: (_, _) => const StatisticsScreen()),
        GoRoute(path: '/weak', builder: (_, _) => const WeakWordsScreen()),
        // Màn hình dev-only: bị loại bỏ hoàn toàn ở bản release.
        if (kDebugMode)
          GoRoute(path: '/dev/gallery', builder: (_, _) => const WidgetGalleryScreen()),
      ],
    );
  }

  /// Các path được phép hiển thị theo đích điều hướng hiện tại.
  /// Guard route admin nằm ngay trong đây: người không phải admin khi
  /// truy cập /admin sẽ bị redirect về /home (hoặc /login nếu chưa
  /// đăng nhập).
  static List<String> _allowedPaths(AuthDestination destination) {
    return switch (destination) {
      AuthDestination.splash => const ['/'],
      AuthDestination.onboarding => const ['/onboarding'],
      AuthDestination.login => const ['/login', '/register', '/forgot-password'],
      AuthDestination.home => const [
        '/home',
        '/topics',
        '/learn',
        '/review',
        '/quiz',
        '/leaderboard',
        '/badges',
        '/profile',
        '/pronunciation',
        '/stats',
        '/weak',
      ],
      AuthDestination.admin => const ['/admin'],
    };
  }

  /// Kiểm tra đường dẫn hiện tại có nằm trong danh sách được phép không.
  /// Khớp chính xác hoặc thuộc nhánh con (vd: `/topics/family` thuộc
  /// `/topics`).
  static bool _isAllowed(String location, List<String> allowed) {
    for (final path in allowed) {
      if (location == path || location.startsWith('$path/')) return true;
    }
    return false;
  }
}

/// Báo cho GoRouter biết cần chạy lại redirect khi auth/profile/onboarding
/// thay đổi.
class _RouterRefreshListenable extends ChangeNotifier {
  _RouterRefreshListenable(this._ref) {
    _subscriptions.add(_ref.listen(authStateProvider, (_, _) => notifyListeners()));
    _subscriptions.add(_ref.listen(currentUserProfileProvider, (_, _) => notifyListeners()));
    _subscriptions.add(_ref.listen(onboardingSeenProvider, (_, _) => notifyListeners()));
  }

  final Ref _ref;
  final List<ProviderSubscription<dynamic>> _subscriptions = [];

  @override
  void dispose() {
    for (final subscription in _subscriptions) {
      subscription.close();
    }
    super.dispose();
  }
}
