enum SourceLookupFailure {
  notFound('source_link_not_found'),
  legacyLink('source_link_legacy'),
  filtered('error_content_filtered');

  final String messageKey;

  const SourceLookupFailure(this.messageKey);
}

class SourceLookupException implements Exception {
  final SourceLookupFailure failure;

  const SourceLookupException(this.failure);

  @override
  String toString() => 'SourceLookupException(${failure.name})';
}
