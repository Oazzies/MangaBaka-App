import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/deeplinks/deep_link_service.dart';
import 'package:mangabaka_app/features/deeplinks/services/share_intent_channel.dart';
import 'package:mangabaka_app/features/source_lookup/services/source_lookup_service.dart';

class _FakeShare extends Fake implements ShareIntentChannel {
  final calls = <String>[];
  Object? initialError;
  String? initial;

  @override
  void listen(ValueChanged<String> onShare) => calls.add('listen');

  @override
  Future<String?> takeInitialShare() async {
    calls.add('take');
    if (initialError case final error?) throw error;
    return initial;
  }

  @override
  void dispose() {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _FakeShare share;
  late DeepLinkService service;

  setUp(() {
    share = _FakeShare();
    service = DeepLinkService(
      sourceLookup: SourceLookupService(),
      shareChannel: share,
    );
  });

  tearDown(() => service.dispose());

  test(
    'listens before taking the launch share, so none slips between',
    () async {
      await service.initShares();
      expect(share.calls, ['listen', 'take']);
    },
  );

  test('a failing launch share never fails startup', () async {
    share.initialError = StateError('channel broke');
    await expectLater(service.initShares(), completes);
  });

  test('a launch share with malformed urls never fails startup', () async {
    share.initial = 'https://example.com/%E0%A4%A https://anilist.co/manga/%E0';
    await expectLater(service.initShares(), completes);
  });

  test('handling malformed shared text does not throw', () {
    expect(
      () => service.handleSharedText('https://mangabaka.org/manga/%E0%A4%A'),
      returnsNormally,
    );
  });
}
