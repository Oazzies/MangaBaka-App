import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/exceptions/server_api_exception.dart';
import 'package:mangabaka_app/features/profile/models/banner_upload.dart';
import 'package:mangabaka_app/features/profile/models/profile_banner.dart';

import '../../support/profile_fixtures.dart';
import 'profile_editor_test_harness.dart';

void main() {
  final h = ProfileEditorTestHarness();
  final json = ProfileEditorTestHarness.json;

  setUp(h.setUp);
  tearDown(h.tearDown);

  /// Holds the PATCH until the test lets it answer.
  Completer<void> holdPatch(String bio) {
    final gate = Completer<void>();
    h.routes['PATCH /v2/my/profile'] = (_) async {
      await gate.future;
      return json({'status': 200, 'data': profileJson(bio: bio)});
    };
    return gate;
  }

  test('nothing is written until a save succeeds', () async {
    expect(h.c.written, isNull);
    h.c.bio.text = 'New';
    await h.c.save();
    expect(h.c.written?.bio, 'New');
  });

  test('a banner written before a refused PATCH counts as written', () async {
    h.answer(
      'PATCH /v2/my/profile',
      (_) => json({'status': 400, 'message': 'Bad Request'}, 400),
    );
    h.c.stageUpload(BannerUpload(name: 'b.png', bytes: Uint8List(4)));
    h.c.bio.text = 'New';
    await expectLater(h.c.save(), throwsA(isA<ServerApiException>()));
    expect(h.c.written?.banner?.source, ProfileBannerSource.upload);
    expect(h.c.dirty, isTrue);
  });

  test('typing during a save is kept, and still unsaved', () async {
    final gate = holdPatch('First');
    h.c.bio.text = 'First';
    final saving = h.c.save();
    await pumpEventQueue();
    expect(h.c.saving, isTrue);
    h.c.bio.text = 'First, then more';
    gate.complete();
    await saving;
    expect(h.c.bio.text, 'First, then more');
    expect(h.c.dirty, isTrue);
    expect(h.c.patchBody(), {'bio': 'First, then more'});
  });

  test('a layout edit during a save stays unsaved', () async {
    final gate = holdPatch('Hello');
    h.c.editLayout((d) => d.removeAt(0));
    final saving = h.c.save();
    await pumpEventQueue();
    h.c.editLayout((d) => d.removeAt(0));
    gate.complete();
    await saving;
    expect(h.c.layout.changed, isTrue);
    expect(h.c.patchBody().keys, ['layout']);
  });

  test('a save that ends after the editor closed touches nothing', () async {
    final gate = holdPatch('Late');
    h.c.bio.text = 'Late';
    final saving = h.c.save();
    await pumpEventQueue();
    h.close();
    gate.complete();
    await expectLater(saving, completes);
  });
}
