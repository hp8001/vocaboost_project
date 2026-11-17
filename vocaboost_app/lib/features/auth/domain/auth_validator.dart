// Validate form đăng nhập / đăng ký — thuần Dart, trả về thông báo
// tiếng Việt (null nghĩa là hợp lệ).

String? validateEmail(String value) {
  final v = value.trim();
  if (v.isEmpty) return 'Vui lòng nhập email';
  final regex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  if (!regex.hasMatch(v)) return 'Email không hợp lệ';
  return null;
}

String? validatePassword(String value) {
  if (value.isEmpty) return 'Vui lòng nhập mật khẩu';
  if (value.length < 6) return 'Mật khẩu phải có ít nhất 6 ký tự';
  return null;
}

String? validateConfirmPassword(String password, String confirm) {
  if (confirm.isEmpty) return 'Vui lòng nhập lại mật khẩu';
  if (password != confirm) return 'Mật khẩu xác nhận không khớp';
  return null;
}

String? validateDisplayName(String value) {
  if (value.trim().isEmpty) return 'Vui lòng nhập tên hiển thị';
  return null;
}
