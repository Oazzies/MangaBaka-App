import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/features/profile/models/profile_banner.dart';
import 'package:mangabaka_app/features/profile/models/profile_details.dart';
import 'package:mangabaka_app/features/profile/screens/profile_editor_screen.dart';
import 'package:mangabaka_app/features/profile/services/profile_api.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';

import '../../support/profile_fixtures.dart';
import '../../support/test_app.dart';
import 'profile_editor_test_harness.dart';

void main() {
  final l10n = LocalizationService();
  final json = ProfileEditorTestHarness.json;
  late Map<String, Future<http.Response> Function()> writes;
  late List<String> sent;
  ProfileDetails? result;
  var popped = false;

  setUp(() async {
    await setUpEnvironment(const Environment());
    sent = [];
    writes = {};
    getIt
      ..unregister<ProfileApi>()
      ..registerSingleton<ProfileApi>(
        ProfileApi(
          auth: getIt<ProfileAuthService>(),
          client: MockClient((r) async {
            final route = '${r.method} ${r.url.path}';
            if (r.method != 'GET') sent.add(route);
            return switch (route) {
              'GET /v2/my/profile' => json(myProfileResponse(links: [])),
              'GET /v2/my/profile/blocks' => json(
                ProfileEditorTestHarness.blocks(),
              ),
              _ => writes[route]!(),
            };
          }),
        ),
      );
  });
  tearDown(tearDownEnvironment);

  Future<void> pump(WidgetTester tester) async {
    popped = false;
    result = null;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await Navigator.of(context).push<ProfileDetails>(
                MaterialPageRoute(
                  builder: (_) => ProfileEditorScreen(
                    pickFile: () async => (
                      name: 'b.png',
                      length: 4,
                      read: () async => Uint8List(4),
                    ),
                  ),
                ),
              );
              popped = true;
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await settle(tester);
  }

  Future<void> back(WidgetTester tester) async {
    await tester.pump();
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await settle(tester);
  }

  testWidgets('back is ignored while a save is on its way', (tester) async {
    final gate = Completer<void>();
    writes['PATCH /v2/my/profile'] = () async {
      await gate.future;
      return json({'status': 200, 'data': profileJson(bio: 'Saved')});
    };
    await pump(tester);
    await tester.enterText(find.byType(TextField).first, 'Saved');
    await tester.tap(find.text(l10n.translate('save')));
    await settle(tester);
    await back(tester);
    expect(find.byType(ProfileEditorScreen), findsOneWidget);
    expect(
      find.text(l10n.translate('profile_edit_discard_title')),
      findsNothing,
    );
    gate.complete();
    await settle(tester);
    expect(popped, isTrue);
    expect(result?.bio, 'Saved');
    await disposeApp(tester);
  });

  testWidgets('a banner saved before a refused PATCH goes back on discard', (
    tester,
  ) async {
    // A rating the default preferences hide, so the test never loads the image.
    writes['PUT /v2/my/profile/banner'] = () async => json({
      'status': 200,
      'data': {...uploadBannerJson(), 'content_rating': 'pornographic'},
    });
    writes['PATCH /v2/my/profile'] = () async =>
        json({'status': 400, 'message': 'Bad Request'}, 400);
    await pump(tester);
    await tester.tap(
      find.text(l10n.translate('profile_edit_banner_upload').toUpperCase()),
    );
    await settle(tester);
    await tester.enterText(find.byType(TextField).first, 'Refused');
    await tester.tap(find.text(l10n.translate('save')));
    await settle(tester);
    expect(sent, ['PUT /v2/my/profile/banner', 'PATCH /v2/my/profile']);

    await back(tester);
    expect(
      find.text(l10n.translate('profile_edit_discard_partly_saved_body')),
      findsOneWidget,
    );
    await tester.tap(find.text(l10n.translate('profile_edit_discard')));
    await settle(tester);
    expect(popped, isTrue);
    expect(result?.banner?.source, ProfileBannerSource.upload);
    await disposeApp(tester);
  });
}
