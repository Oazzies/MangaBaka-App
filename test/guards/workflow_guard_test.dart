import 'package:flutter_test/flutter_test.dart';

import 'rules/workflow_rule.dart';
import 'support/guard.dart';

void main() {
  test('workflows are pinned, scoped and safe', () {
    expectGuard(workflowRule);
  });

  group('fixture', () {
    const sha = '0123456789abcdef0123456789abcdef01234567';

    test('catches each kind', () {
      final found = runFixture(workflowRule, {
        '$workflowsDir/ci.yml':
            '''
on: [push, pull_request_target]
jobs:
  build:
    runs-on: ubuntu-latest
    env:
      MANGABAKA_ALLOW_DEBUG_SIGNING: 'true'
    steps:
      - uses: actions/checkout@v4
      - uses: actions/cache@$sha
''',
        '$workflowsDir/broken.yml': 'jobs: [',
      });
      expect(
        found.map((v) => '${v.path.split('/').last}:${v.line} ${v.kind}'),
        unorderedEquals([
          'ci.yml:1 pull-request-target',
          'ci.yml:3 job-permissions',
          'ci.yml:6 debug-signing',
          'ci.yml:8 unpinned-action',
          'ci.yml:9 version-comment',
          'broken.yml:1 parse',
        ]),
      );
    });

    test('accepts a pinned, scoped workflow and an excuse', () {
      const ok = 'workflow-ok';
      final found = runFixture(workflowRule, {
        '$workflowsDir/ci.yml':
            '''
on:
  pull_request:
permissions:
  contents: read
jobs:
  build:
    permissions:
      contents: read
    steps:
      - uses: actions/checkout@$sha # v4.2.2
      - uses: ./.github/actions/local
      # $ok: the vendor publishes no tags, only a moving branch
      - uses: vendor/action@main
  reuse:
    permissions: {}
    uses: org/repo/.github/workflows/w.yml@$sha # v1.0.0
''',
      });
      expect(found, isEmpty);
    });
  });
}
