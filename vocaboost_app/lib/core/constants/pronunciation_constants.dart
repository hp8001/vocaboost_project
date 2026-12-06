/// Cấu hình Luyện phát âm (P9).
///
/// Nguồn sự thật: docs/master_plan_v33.json > pronunciation_flow,
/// stt_normalization, tech_stack.ai_ml.confidence_gate.
/// Không rải số trong code (quy tắc dự án).
abstract final class PronunciationConstants {
  PronunciationConstants._();

  // ── Confidence gate (cổng độ tin cậy STT) ──
  /// Ngưỡng confidence của kết quả STT (0.0–1.0).
  ///
  /// Là NGƯỠNG KHỞI ĐIỂM — sẽ được tinh chỉnh bằng thực nghiệm ở tuần 12, 15
  /// (plan v33 > tech_stack.ai_ml.confidence_gate.confidence_threshold_note).
  static const double confidenceThreshold = 0.7;

  // ── Ngưỡng điểm & phân loại (pronunciation_flow.step9) ──
  /// Điểm tối thiểu để coi là đạt (được cộng XP).
  static const int minPassScore = 70;

  /// Phân loại Xuất sắc: 90–100.
  static const int excellentMinScore = 90;

  /// Phân loại Tốt: 70–89.
  static const int goodMinScore = 70;

  /// Phân loại Khá: 50–69.
  static const int fairMinScore = 50;

  // ── XP theo tier (pronunciation_flow.step11 / xp_gamification) ──
  /// XP cho tier Xuất sắc.
  static const int excellentXp = 15;

  /// XP cho tier Tốt.
  static const int goodXp = 8;

  // ── STT (speech_to_text 7.5.0) ──
  /// Mã locale ÉP buộc dùng cho nghe/chấm phát âm (plan > stt_normalization).
  ///
  /// Định dạng `en_US` (Android trả `en_US`, iOS có thể dùng `en-US` — hàm so
  /// khớp dung thứ containsLocale trong SpeechToTextService xử lý cả hai).
  /// KHÔNG bao giờ tự rơi về locale mặc định của máy khi engine thiếu en_US →
  /// LocaleUnavailable.
  static const String speechLocaleId = 'en_US';

  /// Thời gian nghe tối đa mỗi lượt (listenFor) — khởi điểm, tinh chỉnh khi thử máy.
  static const Duration maxListeningDuration = Duration(seconds: 8);

  /// Thời gian im lặng tối đa trước khi coi là hết lời (pauseFor) — khởi điểm,
  /// tinh chỉnh khi thử máy.
  static const Duration maxSilenceDuration = Duration(seconds: 4);

  /// Đệm thời gian an toàn cho timer phòng vệ của SpeechToTextService
  /// (timer = maxListeningDuration + độ trễ này). Không rải số ma thuật.
  static const Duration sttDefensiveTimeoutBuffer = Duration(seconds: 5);

  /// Timeout cho `SpeechToText.initialize` (có thể hiện hộp xin quyền micro).
  /// Khởi điểm — tinh chỉnh khi thử máy.
  static const Duration sttInitializeTimeout = Duration(seconds: 20);

  /// Timeout cho `hasPermission` / `locales`. Khởi điểm — tinh chỉnh khi thử máy.
  static const Duration sttQueryTimeout = Duration(seconds: 5);

  /// Timeout cho lời gọi `listen()` phải trả về. Khởi điểm — tinh chỉnh khi thử máy.
  static const Duration sttStartTimeout = Duration(seconds: 5);

  /// Sau khi `listen()` trả về mà KHÔNG có bất kỳ sự kiện nào
  /// (onStatus/onResult/onError) — coi như dịch vụ không phản hồi.
  /// Khởi điểm — tinh chỉnh khi thử máy.
  static const Duration sttNoResponseTimeout = Duration(seconds: 6);

  /// Timeout cho lời gọi plugin `cancel()` — không chờ quá mức này (hủy luôn
  /// có hiệu lực ngay). Khởi điểm — tinh chỉnh khi thử máy.
  static const Duration sttCancelTimeout = Duration(seconds: 2);

  /// Timeout riêng cho `locales()` (cache, gọi tối đa 1 lần/service).
  /// Khởi điểm — tinh chỉnh khi thử máy.
  static const Duration sttLocalesTimeout = Duration(seconds: 2);

  /// Nếu nhận 'notListening'/'done' trong khoảng này sau 'listening' của chính
  /// lượt mà chưa có kết quả nào → coi là dừng giả (máy chưa chọn dịch vụ
  /// nhận dạng mặc định). Khởi điểm — tinh chỉnh khi thử máy.
  static const Duration sttMinListenDuration = Duration(milliseconds: 500);

  /// Chờ kết quả cuối sau khi lượt nghe kết thúc bình thường (notListening/
  /// done) trước khi dùng kết quả tạm hoặc kết luận NoSpeech.
  /// Khởi điểm — tinh chỉnh khi thử máy.
  static const Duration sttResultGraceDuration = Duration(seconds: 3);

  /// Sau khi lượt nghe đã kết thúc (notListening/done) và có kết quả tạm
  /// (partial), chờ tối đa khoảng này để nhận kết quả tạm mới nhất rồi hoàn tất
  /// Success bằng kết quả đó — KHÔNG chờ final của plugin (~ +2s sau done). Mỗi
  /// kết quả tạm mới đặt lại đồng hồ. Khởi điểm — tinh chỉnh khi thử máy.
  static const Duration sttPartialSettleDuration = Duration(milliseconds: 500);

  /// Cửa sổ sau khi một lượt kết thúc: nếu lượt mới bắt đầu trong khoảng này,
  /// gọi engine.cancel() trước để xả kết quả/sự kiện còn treo của lượt cũ.
  /// Khởi điểm — tinh chỉnh khi thử máy.
  static const Duration sttFlushWindow = Duration(seconds: 3);

  /// Chờ sau engine.cancel() xả (D4) trước khi gọi listen cho lượt mới — để sự
  /// kiện hủy (notListening/doneNoResult) dội về trước 'listening' mới.
  /// Khởi điểm — tinh chỉnh khi thử máy.
  static const Duration sttFlushSettleDuration = Duration(milliseconds: 200);

  // ── ML Kit Language ID (google_mlkit_language_id 1.0.3) ──
  /// Ngưỡng confidence của LanguageIdentifier.
  ///
  /// Lưu ý: constructor `LanguageIdentifier` của gói 1.0.3 **bắt buộc** tham số
  /// này (không có giá trị mặc định trong gói). README của gói dùng 0.5 — cũng
  /// là giá trị mặc định của Google ML Kit native. Không tinh chỉnh ở lát này
  /// (P9-2).
  static const double languageIdConfidenceThreshold = 0.5;

  // ── Phiên luyện (pronunciation_flow.step1) ──
  /// Số từ tối đa trong một phiên Luyện phát âm.
  static const int wordsPerSession = 10;

  /// Số từ (token) tối đa của một từ/cụm từ được chấm điểm.
  ///
  /// Plan v33 > stt_normalization.scope_limit: chỉ chấm từ đơn và cụm từ
  /// ngắn. Từ/cụm có nhiều hơn mức này (đếm token sau normalizeForScoring)
  /// sẽ bị loại khỏi danh sách luyện.
  static const int maxPhraseWords = 3;
}
