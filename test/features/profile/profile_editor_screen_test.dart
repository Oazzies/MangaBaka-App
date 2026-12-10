import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_theme.dart';
import 'package:mangabaka_app/core/theme/presets/theme_presets.dart';
import 'package:mangabaka_app/features/profile/screens/profile_editor_screen.dart';
import 'package:mangabaka_app/features/profile/widgets/editor/profile_editor_actions.dart';
import 'package:mangabaka_app/features/profile/widgets/editor/profile_layout_block_row.dart';

import '../../support/fake_backend.dart';
import '../../support/profile_fixtures.dart';
import '../../support/test_app.dart';

/// Records every write and answers it; GETs go to the shared fake API.
class _WriteBackend extends FakeBackend {
  final List<(String, String, Object?)> writes = [];
  (int, Object?)? refusal;

  @override
  (int, Object?) respondTo(String method, Uri uri, List<int> body) {
    if (method == 'GET') return super.respondTo(method, uri, body);
    writes.add((
      method,
      uri.path,
      body.isEmpty ? null : jsonDecode(utf8.decode(body)),
    ));
    return refusal ?? (200, {'status': 200, 'data': profileJson(links: [])});
  }
}

void main() {
  late _WriteBackend backend;
  final l10n = LocalizationService();

  setUp(() async {
    await setUpEnvironment(const Environment());
    HttpOverrides.global = backend = _WriteBackend();
  });
  tearDown(tearDownEnvironment);

  Future<void> pump(
    WidgetTester tester, {
    BannerFilePicker pickFile = pickBannerFile,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(inkPalette, showTooltips: false),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ProfileEditorScreen(pickFile: pickFile),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await settle(tester);
  }

  Finder bio() => find.byType(TextField).first;
  Future<void> back(WidgetTester tester) async {
    await tester.pump();
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await settle(tester);
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.text(l10n.translate('save')));
    await settle(tester);
  }

  testWidgets('saving sends only the bio that changed, then closes', (
    tester,
  ) async {
    await pump(tester);
    await tester.enterText(bio(), 'A brand new bio');
    await save(tester);
    final (method, path, body) = backend.writes.single;
    expect((method, path), ('PATCH', '/v2/my/profile'));
    expect(body, {'bio': 'A brand new bio'});
    expect(find.byType(ProfileEditorScreen), findsNothing);
    await disposeApp(tester);
  });

  testWidgets('leaving with changes asks first', (tester) async {
    await pump(tester);
    await tester.enterText(bio(), 'Unsaved');
    await back(tester);
    expect(find.text(l10n.translate('profile_edit_discard_title')), findsOne);
    await tester.tap(find.text(l10n.translate('profile_edit_keep_editing')));
    await settle(tester);
    expect(find.byType(ProfileEditorScreen), findsOneWidget);

    await back(tester);
    await tester.tap(find.text(l10n.translate('profile_edit_discard')));
    await settle(tester);
    expect(find.byType(ProfileEditorScreen), findsNothing);
    expect(backend.writes, isEmpty);
    await disposeApp(tester);
  });

  testWidgets('leaving without changes asks nothing', (tester) async {
    await pump(tester);
    await back(tester);
    expect(find.byType(ProfileEditorScreen), findsNothing);
    await disposeApp(tester);
  });

  for (final (name, length, key) in [
    ('huge.png', 15 * 1024 * 1024 + 1, 'profile_edit_banner_too_large'),
    ('photo.bmp', 10, 'profile_edit_banner_unsupported'),
    ('unknown.png', null, 'profile_edit_banner_unreadable'),
  ]) {
    testWidgets('$name is refused before it is read or sent', (tester) async {
      var read = false;
      await pump(
        tester,
        pickFile: () async => (
          name: name,
          length: length,
          read: () async {
            read = true;
            return Uint8List(0);
          },
        ),
      );
      await tester.tap(
        find.text(l10n.translate('profile_edit_banner_upload').toUpperCase()),
      );
      await settle(tester);
      expect(find.text(l10n.translate(key)), findsOneWidget);
      expect(read, isFalse);
      await save(tester);
      expect(backend.writes, isEmpty);
      await disposeApp(tester);
    });
  }

  testWidgets('a file larger than it claimed is refused once read', (
    tester,
  ) async {
    await pump(
      tester,
      pickFile: () async => (
        name: 'liar.png',
        length: 10,
        read: () async => Uint8List(15 * 1024 * 1024 + 1),
      ),
    );
    await tester.tap(
      find.text(l10n.translate('profile_edit_banner_upload').toUpperCase()),
    );
    await settle(tester);
    expect(
      find.text(l10n.translate('profile_edit_banner_too_large')),
      findsOneWidget,
    );
    expect(find.text(l10n.translate('profile_edit_banner_undo')), findsNothing);
    await disposeApp(tester);
  });

  testWidgets('an invalid link is shown and nothing is sent', (tester) async {
    await pump(tester);
    await tester.tap(find.text(l10n.translate('profile_edit_add_link')));
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, 'ftp://example.com');
    await save(tester);
    expect(backend.writes, isEmpty);
    expect(
      find.text(l10n.translate('profile_edit_link_not_http')),
      findsWidgets,
    );
    expect(find.byType(ProfileEditorScreen), findsOneWidget);
    await disposeApp(tester);
  });

  testWidgets('a newer layout on the server offers a reload', (tester) async {
    backend.refusal = (
      409,
      {'status': 409, 'message': 'Conflict', 'code': 'newer_profile_blocks'},
    );
    await pump(tester);
    await tester.tap(find.text(l10n.translate('profile_edit_tab_layout')));
    await settle(tester);
    final rows = find.byType(ProfileLayoutBlockRow);
    final before = tester.widgetList(rows).length;
    await tester.tap(
      find
          .descendant(
            of: rows.first,
            matching: find.byTooltip(
              l10n.translate('profile_edit_remove_block'),
            ),
          )
          .first,
    );
    await settle(tester);
    expect(tester.widgetList(rows).length, before - 1);
    await save(tester);
    expect(backend.writes.single.$1, 'PATCH');
    expect(
      find.text(l10n.translate('profile_edit_reload_layout')),
      findsOneWidget,
    );
    await tester.tap(find.text(l10n.translate('profile_edit_reload_layout')));
    await settle(tester);
    expect(tester.widgetList(rows).length, before);
    await disposeApp(tester);
  });
}
