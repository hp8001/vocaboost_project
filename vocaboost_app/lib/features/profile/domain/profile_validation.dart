import '../../../core/constants/profile_constants.dart';

/// Kết quả kiểm tra hợp lệ tên hiển thị.
class ProfileNameValidation {
  const ProfileNameValidation({
    required this.isValid,
    required this.normalized,
    this.errorMessage,
  });

  final bool isValid;

  /// Giá trị đã chuẩn hóa (trim + gộp khoảng trắng liên tiếp thành một) —
  /// controller ghi đúng giá trị này khi hợp lệ.
  final String normalized;

  /// Thông báo lỗi tiếng Việt (null khi hợp lệ).
  final String? errorMessage;
}

/// Kiểm tra hợp lệ tên hiển thị — logic thuần Dart (không Flutter/Firebase).
///
/// Quy tắc: trim + gộp khoảng trắng; không rỗng; độ dài theo rune nằm trong
/// [ProfileConstants.displayNameMinLength, displayNameMaxLength] (biên đều hợp
/// lệ). Thông báo lỗi nội suy min/max từ [ProfileConstants] — không viết cứng.
abstract final class ProfileValidation {
  ProfileValidation._();

  static ProfileNameValidation displayName(String raw) {
    final normalized = _normalize(raw);

    if (normalized.isEmpty) {
      return const ProfileNameValidation(
        isValid: false,
        normalized: '',
        errorMessage: 'Vui lòng nhập tên hiển thị',
      );
    }

    final length = normalized.runes.length;
    if (length < ProfileConstants.displayNameMinLength) {
      return ProfileNameValidation(
        isValid: false,
        normalized: normalized,
        errorMessage: 'Tên hiển thị phải có ít nhất '
            '${ProfileConstants.displayNameMinLength} ký tự',
      );
    }
    if (length > ProfileConstants.displayNameMaxLength) {
      return ProfileNameValidation(
        isValid: false,
        normalized: normalized,
        errorMessage: 'Tên hiển thị không được vượt quá '
            '${ProfileConstants.displayNameMaxLength} ký tự',
      );
    }
    return ProfileNameValidation(isValid: true, normalized: normalized);
  }

  static String _normalize(String value) =>
      value.trim().replaceAll(RegExp(r'\s+'), ' ');
}
