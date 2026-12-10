import 'package:flutter/material.dart';

/// Hộp thoại giải thích tiếng Việt trước khi xin quyền hệ thống.
///
/// Trả true nếu người dùng chọn 'Cho phép' (false nếu 'Để sau'/đóng).
Future<bool> showReminderPermissionDialog(BuildContext context) async {
  return await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Cho phép thông báo'),
          content: const Text(
            'Cho phép VocaBoost nhắc bạn ôn từ và giữ chuỗi học?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Để sau'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Cho phép'),
            ),
          ],
        ),
      ) ??
      false;
}
