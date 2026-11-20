// Chính sách dữ liệu offline (P5-offline) — domain thuần Dart, không import
// Firebase/Flutter để có thể unit test độc lập.

/// Ngoại lệ miền: kết quả đọc rỗng đến từ cache cục bộ (offline) nhưng chưa
/// từng có dữ liệu được tải — phân biệt với "rỗng thật" từ server.
class OfflineDataUnavailableException implements Exception {
  const OfflineDataUnavailableException();

  @override
  String toString() =>
      'OfflineDataUnavailableException: Chưa có dữ liệu offline. '
      'Hãy kết nối mạng để tải.';
}

/// Ném [OfflineDataUnavailableException] khi kết quả rỗng (`isEmpty`) và đến từ
/// cache (`fromCache`). Trả về bình thường trong mọi trường hợp còn lại:
/// - rỗng nhưng từ server (fromCache=false): "rỗng thật" → trả danh sách rỗng;
/// - không rỗng từ cache: có dữ liệu offline → dùng bình thường.
void ensureAvailable({required bool isEmpty, required bool fromCache}) {
  if (isEmpty && fromCache) {
    throw const OfflineDataUnavailableException();
  }
}

/// Có nên prefetch tại thời điểm [now] không? Có nếu chưa từng prefetch thành
/// công ([lastRunUtc] == null) hoặc đã qua tối thiểu [interval] kể từ mốc đó.
/// Mọi so sánh đều chuẩn hóa về UTC.
bool shouldPrefetch(DateTime? lastRunUtc, DateTime now, Duration interval) {
  if (lastRunUtc == null) return true;
  return now.toUtc().difference(lastRunUtc.toUtc()) >= interval;
}

/// Kiểm tra mã lỗi Firestore có phải do offline/không kết nối được server.
bool isOfflineErrorCode(String code) => code == 'unavailable';
