import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_top_bar.dart';

/// Home placeholder — chỉ để route /home hoạt động.
///
/// P5: thêm lối vào tạm thời tới danh sách chủ đề (/topics) để flow
/// "Xem chủ đề" chạm tới được; sẽ được thay bằng màn Home thật ở task sau.
///
/// P-FIX (P7b-4): Home KHÔNG có ô nhập chữ nên Scaffold dùng
/// `resizeToAvoidBottomInset: false` — vùng body không bị bàn phím thu hẹp
/// trong lúc chuyển cảnh từ màn có bàn phím (Điền từ / Nghe và gõ /
/// Đăng nhập / Đăng ký), tránh tràn bố cục khi bàn phím đang đóng.
/// Màn Home thật (P8/L02) PHẢI giữ nguyên tính chất này: không tràn khi
/// bàn phím đang đóng.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      // Không thu hẹp body theo bàn phím (Home không có ô nhập chữ).
      resizeToAvoidBottomInset: false,
      appBar: const AppTopBar(title: 'Trang chủ'),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Home — sẽ hoàn thiện ở P5',
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            AppButton(
              label: 'Xem chủ đề',
              onPressed: () => context.go('/topics'),
            ),
            const SizedBox(height: 12),
            // TODO(P8): thay bằng Home thật.
            AppButton(
              label: 'Ôn tập',
              variant: AppButtonVariant.outlined,
              onPressed: () => context.push('/review'),
            ),
            const SizedBox(height: 12),
            // Lối vào tạm P7b: sẽ được thay ở màn Home thật.
            AppButton(
              label: 'Trắc nghiệm',
              variant: AppButtonVariant.outlined,
              onPressed: () => context.push('/quiz/mc'),
            ),
            const SizedBox(height: 12),
            // Lối vào tạm P7b-2b: Điền từ.
            AppButton(
              label: 'Điền từ',
              variant: AppButtonVariant.outlined,
              onPressed: () => context.push('/quiz/fill'),
            ),
            const SizedBox(height: 12),
            // Lối vào tạm P7b-3: Nghe và gõ.
            AppButton(
              label: 'Nghe và gõ',
              variant: AppButtonVariant.outlined,
              onPressed: () => context.push('/quiz/listen'),
            ),
          ],
        ),
      ),
    );
  }
}