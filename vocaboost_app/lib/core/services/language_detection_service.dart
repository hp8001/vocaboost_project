import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Service phát hiện ngôn ngữ của chuỗi nhập vào (P7b-2a).
///
/// Interface — bản Heuristic thuần Dart dưới đây là giải pháp tạm thời;
/// P9 sẽ thay bằng Google ML Kit Language Identification
/// (google_mlkit_language_id) qua cùng interface này.
abstract interface class LanguageDetectionService {
  /// Trả về mã ngôn ngữ: 'en' | 'vi' | 'und' (không xác định).
  Future<String> detectLanguageCode(String text);
}

/// Cài đặt heuristic (thuần Dart — không import Flutter/Firebase).
///
/// Luật (chạy trên chuỗi GỐC đã trim):
/// - Có chữ cái đặc trưng tiếng Việt (ă â đ ê ô ơ ư và các chữ có dấu
///   thanh, cả hoa/thường) → 'vi'.
/// - Có ký tự ngoài chữ cái Latin cơ bản / khoảng trắng / dấu gạch nối /
///   dấu nháy (thẳng ' và cong ’ U+2019) — kể cả chuỗi chỉ có số, hoặc
///   rỗng sau trim → 'und'.
/// - Còn lại → 'en'.
///
/// GIỚI HẠN ĐÃ BIẾT: heuristic KHÔNG bắt được tiếng Việt không dấu
/// (vd "me") — chấp nhận đến khi có ML Kit (P9).
class HeuristicLanguageDetectionService implements LanguageDetectionService {
  const HeuristicLanguageDetectionService();

  static const String _vietnameseLetters =
      'àáảãạăắằẳẵặâấầẩẫậèéẻẽẹêếềểễệìíỉĩị'
      'òóỏõọôốồổỗộơớờởỡợùúủũụưứừửữựýỳỷỹỵđ';
  static const String _vietnameseLettersUpper =
      'ÀÁẢÃẠĂẮẰẲẴẶÂẤẦẨẪẬÈÉẺẼẸÊẾỀỂỄỆÌÍỈĨỊ'
      'ÒÓỎÕỌÔỐỒỔỖỘƠỚỜỞỠỢÙÚỦŨỤƯỨỪỬỮỰÝỲỶỸỴĐ';

  static final RegExp _vietnameseRegex = RegExp(
    '[$_vietnameseLetters$_vietnameseLettersUpper]',
  );

  /// Ký tự được phép trong văn bản tiếng Anh đơn giản: chữ cái Latin cơ
  /// bản, khoảng trắng, gạch nối, dấu nháy thẳng ' và cong ’ (U+2019).
  static final RegExp _nonBasicLatin = RegExp(r"[^A-Za-z\s'’-]");

  @override
  Future<String> detectLanguageCode(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return 'und';
    if (_vietnameseRegex.hasMatch(trimmed)) return 'vi';
    if (_nonBasicLatin.hasMatch(trimmed)) return 'und';
    return 'en';
  }
}

/// Provider Riverpod — P9 sẽ override bằng ML Kit.
final languageDetectionServiceProvider = Provider<LanguageDetectionService>(
  (_) => const HeuristicLanguageDetectionService(),
);
