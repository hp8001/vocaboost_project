import 'avatar_initials.dart';

/// Quyết định hiển thị avatar — logic thuần Dart (không Flutter/Firebase).
///
/// Ưu tiên ảnh Google nếu có: [NetworkAvatar] CHỈ khi photoUrl (sau trim) parse
/// được là URI tuyệt đối có scheme `https` và có host. Mọi trường hợp khác
/// (null, rỗng, chỉ khoảng trắng, http, không phải URL, data:/file: ...) →
/// [InitialsAvatar] (dùng AvatarInitials + AvatarColorIndex). KHÔNG ghi
/// photoUrl, KHÔNG đổi schema.
sealed class AvatarSpec {
  const AvatarSpec();

  factory AvatarSpec.of({
    required String displayName,
    required String uid,
    String? photoUrl,
  }) {
    final candidate = photoUrl?.trim() ?? '';
    if (candidate.isNotEmpty) {
      final uri = Uri.tryParse(candidate);
      if (uri != null && uri.isScheme('https') && uri.host.isNotEmpty) {
        return NetworkAvatar(uri.toString());
      }
    }
    return InitialsAvatar(
      letter: AvatarInitials.of(displayName),
      colorIndex: AvatarColorIndex.of(uid),
    );
  }
}

/// Avatar dùng ảnh mạng (https).
class NetworkAvatar extends AvatarSpec {
  const NetworkAvatar(this.url);

  final String url;
}

/// Avatar chữ cái đầu + màu cố định theo uid.
class InitialsAvatar extends AvatarSpec {
  const InitialsAvatar({required this.letter, required this.colorIndex});

  final String letter;
  final int colorIndex;
}
