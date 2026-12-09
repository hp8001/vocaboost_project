import '../../../core/constants/statistics_constants.dart';
import 'study_session.dart';

/// Giao diện đọc phiên học (`users/{uid}/sessions`) cho màn Thống kê (L07).
///
/// Domain thuần Dart — cài đặt thật (Firestore) nằm ở tầng data.
abstract interface class StudySessionReader {
  /// Lấy các phiên có `date >= since` (UTC), sắp xếp TĂNG DẦN theo ngày,
  /// tối đa [StatisticsConstants.studySessionsFetchLimit] phiên.
  ///
  /// Giới hạn áp dụng trên truy vấn GIẢM DẦN rồi đảo thành tăng dần → luôn
  /// giữ các phiên MỚI NHẤT (cắt phần CŨ).
  Future<List<StudySession>> fetchSince({
    required String uid,
    required DateTime since,
  });

  /// Ngày phiên SỚM NHẤT trong toàn bộ lịch sử; null khi chưa có phiên nào.
  /// Bản ghi sai định dạng bị bỏ qua (không crash).
  Future<DateTime?> fetchFirstSessionDate({required String uid});
}
