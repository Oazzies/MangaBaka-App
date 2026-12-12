import 'package:mangabaka_app/features/deeplinks/deep_link_target.dart';
import 'package:mangabaka_app/features/source_lookup/models/source_link.dart';
import 'package:mangabaka_app/features/source_lookup/services/source_link_parser.dart';

/// Apps share a title and a link together, so the link is searched for, not expected alone.
sealed class SharedTextRoute {
  const SharedTextRoute();

  static SharedTextRoute of(String text) {
    final whole = SourceLinkParser.parse(text);
    if (whole != null) return SharedSourceLink(whole);
    for (final uri in SourceLinkParser.urlsIn(text)) {
      if (DeepLinkTarget.isOurs(uri)) {
        final target = _targetOf(uri);
        if (target != null) return SharedDeepLink(target);
        continue;
      }
      final link = SourceLinkParser.fromUri(uri);
      if (link != null) return SharedSourceLink(link);
    }
    return const SharedNothing();
  }

  /// `pathSegments` throws on a malformed percent-escape; that link is skipped.
  static DeepLinkTarget? _targetOf(Uri uri) {
    try {
      return DeepLinkTarget.parse(uri);
    } on FormatException {
      return null;
    }
  }
}

class SharedSourceLink extends SharedTextRoute {
  final SourceLink link;
  const SharedSourceLink(this.link);
}

class SharedDeepLink extends SharedTextRoute {
  final DeepLinkTarget target;
  const SharedDeepLink(this.target);
}

class SharedNothing extends SharedTextRoute {
  const SharedNothing();
}
