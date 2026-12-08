import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/deeplinks/deep_link_registrar.dart';

void main() {
  test('one desktop entry claims every scheme', () {
    final entry = DeepLinkRegistrar.linuxDesktopEntry(
      execPath: '/apps/MangaBaka.AppImage',
      schemes: {'mangabaka', 'dev.oazzies.mangabaka'},
    );

    expect(entry, contains('Exec="/apps/MangaBaka.AppImage" %u'));
    expect(
      entry,
      contains(
        'MimeType=x-scheme-handler/dev.oazzies.mangabaka;'
        'x-scheme-handler/mangabaka;\n',
      ),
    );
  });

  test('the entry does not depend on scheme order', () {
    String entry(Set<String> schemes) => DeepLinkRegistrar.linuxDesktopEntry(
      execPath: '/bin/app',
      schemes: schemes,
    );

    expect(entry({'b', 'a'}), entry({'a', 'b'}));
  });

  test('an unchanged entry is not written again', () async {
    final dir = await Directory.systemTemp.createTemp('registrar');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/applications/mangabaka.desktop');

    expect(await DeepLinkRegistrar.writeIfChanged(file, 'a'), isTrue);
    expect(await DeepLinkRegistrar.writeIfChanged(file, 'a'), isFalse);
    expect(await DeepLinkRegistrar.writeIfChanged(file, 'b'), isTrue);
    expect(file.readAsStringSync(), 'b');
  });
}
