import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/features/updates/services/release_downloader.dart';

final _url = Uri.parse(
  'https://github.com/Oazzies/MangaBaka-App/releases/download/v1/manifest.txt',
);

void main() {
  ReleaseDownloader serving(http.Response Function(http.Request) handler) =>
      ReleaseDownloader(MockClient((request) async => handler(request)));

  test('follows a redirect to the asset host', () async {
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

    final response = await downloader.open(_url);

    expect(await response.stream.bytesToString(), 'tag v1\n');
  });

  test('refuses a redirect away from GitHub', () async {
    final downloader = serving(
      (_) => http.Response(
        '',
        302,
        headers: {'location': 'https://evil.example/m'},
      ),
    );

    await expectLater(downloader.open(_url), throwsA(isA<NetworkException>()));
  });
}
