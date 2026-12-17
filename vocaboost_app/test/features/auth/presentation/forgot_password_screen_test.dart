import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/core/constants/auth_constants.dart';
import 'package:vocaboost_app/core/widgets/app_button.dart';
import 'package:vocaboost_app/features/auth/data/password_reset_service.dart';
import 'package:vocaboost_app/features/auth/presentation/providers/password_reset_providers.dart';
import 'package:vocaboost_app/features/auth/presentation/screens/forgot_password_screen.dart';

class _FakeService implements PasswordResetService {
  _FakeService(this.outcome);

  final PasswordResetOutcome outcome;
  final List<String> sentTo = [];

  @override
  Future<PasswordResetOutcome> sendResetEmail(String email) async {
    sentTo.add(email);
    return outcome;
  }
}

Future<_FakeService> _pump(
  WidgetTester tester,
  PasswordResetOutcome outcome,
) async {
  final service = _FakeService(outcome);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [passwordResetServiceProvider.overrideWithValue(service)],
      child: const MaterialApp(home: ForgotPasswordScreen()),
    ),
  );
  return service;
}

/// Nút gửi là AppButton đầu tiên trên màn.
AppButton _sendButton(WidgetTester tester) =>
    tester.widget<AppButton>(find.byType(AppButton).first);

Future<void> _enterEmailAndTapSend(WidgetTester tester, String email) async {
  await tester.enterText(find.byType(TextField), email);
  await tester.tap(find.text('Gửi yêu cầu đổi mật khẩu'));
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets('email sai định dạng → báo lỗi, không gọi dịch vụ',
      (tester) async {
    final service = await _pump(tester, PasswordResetOutcome.sent);

    await _enterEmailAndTapSend(tester, 'abc');

    expect(find.text('Email không hợp lệ'), findsOneWidget);
    expect(service.sentTo, isEmpty);
    expect(find.textContaining('Đã gửi email'), findsNothing);
  });

  testWidgets('gửi thành công → nút mờ đếm ngược 60s, hiện thông báo và dòng quay về',
      (tester) async {
    final service = await _pump(tester, PasswordResetOutcome.sent);

    // Chưa gửi: chưa có thông báo và chưa có dòng quay về đăng nhập.
    expect(find.text('Quay về trang đăng nhập'), findsNothing);

    await _enterEmailAndTapSend(tester, 'hocvien@example.com');

    expect(service.sentTo, ['hocvien@example.com']);
    expect(find.textContaining('Đã gửi email'), findsOneWidget);
    expect(find.text('Quay về trang đăng nhập'), findsOneWidget);
    expect(find.text('Gửi lại sau 60s'), findsOneWidget);
    expect(_sendButton(tester).onPressed, isNull);

    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Gửi lại sau 59s'), findsOneWidget);

    await tester.pump(PasswordResetConstants.resendCooldown);
    expect(find.text('Gửi lại yêu cầu'), findsOneWidget);
    expect(_sendButton(tester).onPressed, isNotNull);
  });

  testWidgets('lỗi mạng → báo lỗi, không đếm ngược, nút vẫn bấm được',
      (tester) async {
    await _pump(tester, PasswordResetOutcome.network);

    await _enterEmailAndTapSend(tester, 'hocvien@example.com');

    expect(find.text('Không có kết nối mạng. Vui lòng thử lại.'),
        findsOneWidget);
    expect(find.textContaining('Đã gửi email'), findsNothing);
    expect(find.text('Gửi yêu cầu đổi mật khẩu'), findsOneWidget);
    expect(_sendButton(tester).onPressed, isNotNull);
  });
}
