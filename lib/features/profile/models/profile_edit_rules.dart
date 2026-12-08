enum LinkProblem { tooMany, notHttp, tooLong }

/// The limits `PATCH /v2/my/profile` enforces, checked before anything is sent.
abstract final class ProfileEditRules {
  static const int bioMax = 2000;
  static const int linksMax = 5;
  static const int linkMax = 500;
  static const int layoutMax = 20;

  static LinkProblem? linkProblem(String link) {
    final text = link.trim();
    if (text.length > linkMax) return LinkProblem.tooLong;
    final uri = Uri.tryParse(text);
    final web =
        uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
    return web ? null : LinkProblem.notHttp;
  }

  /// The first problem among [links], blank ones ignored, with the index it is at.
  static (int, LinkProblem)? linksProblem(List<String> links) {
    final filled = cleanLinks(links);
    for (final (i, link) in links.indexed) {
      if (link.trim().isEmpty) continue;
      final problem = linkProblem(link);
      if (problem != null) return (i, problem);
    }
    if (filled.length > linksMax) return (linksMax, LinkProblem.tooMany);
    return null;
  }

  static List<String> cleanLinks(Iterable<String> links) => [
    for (final l in links)
      if (l.trim().isNotEmpty) l.trim(),
  ];
}
