import 'package:cloud_firestore/cloud_firestore.dart';

/// Helper dùng chung MỚI cho phần tiến độ: chuyển DateTime ↔ Timestamp (UTC).
///
/// KHÔNG refactor các chỗ khác trong codebase (theo yêu cầu P7a-1).
/// Firestore trả `Timestamp` khi đọc; model domain dùng [DateTime] UTC.

/// Chuyển giá trị timestamp từ Firestore (Timestamp hoặc DateTime) về DateTime UTC.
DateTime? timestampToDateTimeUtc(Object? value) {
  if (value == null) return null;
  if (value is Timestamp) return value.toDate().toUtc();
  if (value is DateTime) return value.toUtc();
  throw FormatException(
    'Không thể chuyển $value (${value.runtimeType}) sang DateTime.',
  );
}

/// Chuyển DateTime (đã quy chuẩn hóa UTC) sang Timestamp để ghi Firestore.
Timestamp dateTimeToTimestamp(DateTime value) => Timestamp.fromDate(value.toUtc());
