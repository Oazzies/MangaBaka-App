import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/features/updates/models/app_release.dart';

/// Which release asset this device may fetch, and from where.
abstract final class ReleaseAssetPolicy {
  static const _abiTokens = ['arm64-v8a', 'armeabi-v7a', 'x86_64', 'x86'];

  static const _assetHosts = {
    'objects.githubusercontent.com',
    'release-assets.githubusercontent.com',
  };

  /// [abis] is best-first. Whole tokens only: `x86` must not pick an `x86_64` build.
  static ReleaseAsset pickApk(List<ReleaseAsset> apks, List<String> abis) {
    for (final abi in abis) {
      for (final apk in apks) {
        if (_hasToken(apk.name, abi)) return apk;
      }
    }
    for (final apk in apks) {
      if (!_abiTokens.any((t) => _hasToken(apk.name, t))) return apk;
    }
    return apks.first;
  }

  static bool _hasToken(String name, String token) => RegExp(
    '(^|[^a-z0-9_])${RegExp.escape(token.toLowerCase())}(\$|[^a-z0-9_])',
  ).hasMatch(name.toLowerCase());

  /// Our own release downloads on github.com, or the asset hosts it redirects to; https only.
  static bool isTrustedDownload(Uri uri) {
    if (uri.scheme != 'https') return false;
    final host = uri.host.toLowerCase();
    if (_assetHosts.contains(host)) return true;
    final prefix =
        '/${AppConstants.githubOwner}/${AppConstants.githubRepo}/releases/download/'
            .toLowerCase();
    return host == 'github.com' && uri.path.toLowerCase().startsWith(prefix);
  }

  /// An AppImage run from a temporary folder would not replace the one the user launches.
  static bool opensReleasePage(ReleaseAsset asset) =>
      asset.name.toLowerCase().endsWith('.appimage');
}
