import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/features/updates/models/app_release.dart';
import 'package:mangabaka_app/features/updates/services/release_downloader.dart';

const _asset = ReleaseAsset(
  name: 'manifest.txt',
  downloadUrl:
      'https://github.com/Oazzies/MangaBaka-App/releases/download/v1/manifest.txt',
  size: 0,
);

void main() {
  ReleaseDownloader serving(http.Response Function(http.Request) handler) =>
      ReleaseDownloader(MockClient((request) async => handler(request)));

  test('reads a small file through a redirect to the asset host', () async {
    final downloader = serving(
      (request) => request.url.host == 'github.com'
          ? http.Response(
              '',
              302,
              headers: {
                'location': 'https://release-assets.githubusercontent.com/m',
              },
            )
          : http.Response('tag v1\n', 200),
    );

    final bytes = await downloader.readSmall(_asset, maxBytes: 64);

    expect(String.fromCharCodes(bytes), 'tag v1\n');
  });

  test('refuses a file larger than allowed', () async {
    final downloader = serving((_) => http.Response('x' * 65, 200));

    await expectLater(
      downloader.readSmall(_asset, maxBytes: 64),
      throwsA(isA<NetworkException>()),
    );
  });

  test('refuses a redirect away from GitHub', () async {
    final downloader = serving(
      (_) => http.Response(
        '',
        302,
        headers: {'location': 'https://evil.example/m'},
      ),
    );

    await expectLater(
      downloader.readSmall(_asset, maxBytes: 64),
      throwsA(isA<NetworkException>()),
    );
  });

  test('refuses a missing file', () async {
    final downloader = serving((_) => http.Response('', 404));

    await expectLater(
      downloader.readSmall(_asset, maxBytes: 64),
      throwsA(isA<NetworkException>()),
    );
  });
}
