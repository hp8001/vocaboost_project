import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Đồng hồ inject được — mặc định [DateTime.now].
///
/// Các lớp gọi phải tự chuẩn hóa về UTC (quy ước dự án: lưu Timestamp UTC).
final nowProvider = Provider<DateTime Function()>((_) => DateTime.now);
