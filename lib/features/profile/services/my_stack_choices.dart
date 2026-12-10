import 'package:mangabaka_app/features/stacks/services/stack_service.dart';

/// `GET /v2/my/stacks` caps `limit` at 50, so a stack picker pages through all of them.
const _pageSize = 50;
const _maxPages = 20;

Future<List<(int, String)>> myStackChoices(StackService stacks) async {
  final out = <(int, String)>[];
  for (var page = 1; page <= _maxPages; page++) {
    final result = await stacks.mine(page: page, limit: _pageSize);
    out.addAll([for (final s in result.items) (s.id, s.title)]);
    if (!result.hasNext) break;
  }
  return out;
}
