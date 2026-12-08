import 'dart:typed_data';

enum BannerUploadProblem { unsupportedType, tooLarge, unknownSize }

/// An image picked to become the banner, held until the editor saves.
class BannerUpload {
  static const int maxBytes = 15 * 1024 * 1024;

  static const Map<String, String> _types = {
    'png': 'image/png',
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'webp': 'image/webp',
    'gif': 'image/gif',
    'avif': 'image/avif',
  };

  static List<String> get extensions => _types.keys.toList();

  final String name;
  final Uint8List bytes;

  const BannerUpload({required this.name, required this.bytes});

  String get contentType => contentTypeOf(name) ?? 'application/octet-stream';

  static String? contentTypeOf(String name) {
    final dot = name.lastIndexOf('.');
    if (dot < 0) return null;
    return _types[name.substring(dot + 1).toLowerCase()];
  }

  /// Checked from the name and size alone, before the file is read or sent.
  /// [length] is null when the platform could not tell the size: too risky to send.
  static BannerUploadProblem? check(String name, int? length) {
    if (contentTypeOf(name) == null) return BannerUploadProblem.unsupportedType;
    if (length == null) return BannerUploadProblem.unknownSize;
    if (length > maxBytes) return BannerUploadProblem.tooLarge;
    return null;
  }
}
