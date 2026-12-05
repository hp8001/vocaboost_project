import 'package:flutter/services.dart';

/// Khóa ứng dụng ở chế độ màn dọc trên điện thoại (màn hình nhỏ).
///
/// Gọi một lần trong `main()` ngay sau `WidgetsFlutterBinding.ensureInitialized()`
/// để `SystemChrome` đặt hướng màn hình trước khi Flutter dựng giao diện.
Future<void> lockPortraitOrientation() =>
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
