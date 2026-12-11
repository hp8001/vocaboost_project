import '../../../core/constants/profile_constants.dart';

/// Chữ cái đầu cho avatar — logic thuần Dart (không Flutter/Firebase).
abstract final class AvatarInitials {
  AvatarInitials._();

  /// Chữ cái đầu (IN HOA) của từ đầu tiên trong tên.
  ///
  /// Lấy rune đầu tiên (sau trim) nên an toàn với tiếng Việt có dấu
  /// (`Đức` → `Đ`) và emoji đầu tên. Tên rỗng / toàn khoảng trắng →
  /// ký tự thay thế [ProfileConstants.avatarFallbackCharacter].
  static String of(String displayName) {
    final trimmed = displayName.trim();
    if (trimmed.isEmpty) return ProfileConstants.avatarFallbackCharacter;
    return String.fromCharCode(trimmed.runes.first).toUpperCase();
  }
}

/// Chỉ số màu avatar (0..avatarPaletteSize-1), ỔN ĐỊNH giữa các lần chạy và
/// các phiên bản SDK — logic thuần Dart, không dùng String.hashCode.
///
/// Thuật toán: FNV-1a 32-bit trên từng code unit (`h ^= u; h = h * prime &
/// 0xFFFFFFFF`), sau đó mask bỏ bit dấu và lấy modulo avatarPaletteSize.
/// Uid rỗng → 0.
abstract final class AvatarColorIndex {
  AvatarColorIndex._();

  static const int _fnvOffsetBasis = 0x811c9dc5;
  static const int _fnvPrime = 0x01000193;

  static int of(String uid) {
    if (uid.isEmpty) return 0;
    var hash = _fnvOffsetBasis;
    for (final unit in uid.codeUnits) {
      hash ^= unit;
      hash = (hash * _fnvPrime) & 0xFFFFFFFF;
    }
    return (hash & 0x7fffffff) % ProfileConstants.avatarPaletteSize;
  }
}
