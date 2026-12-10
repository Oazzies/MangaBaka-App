import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/profile/models/profile_block.dart';
import 'package:mangabaka_app/features/profile/models/profile_details.dart';
import 'package:mangabaka_app/features/profile/widgets/blocks/profile_blocks_view.dart';
import 'package:mangabaka_app/features/profile/widgets/header/profile_header.dart';
import 'package:mangabaka_app/features/profile/widgets/header/tap_to_load_image.dart';

import '../../support/profile_block_fixtures.dart';
import '../../support/profile_header_harness.dart';

const _image = '![my shelf](https://example.com/shelf.png)';

void main() {
  setUp(setUpProfileHeader);

  Future<void> pumpBlocks(WidgetTester tester, {required bool own}) =>
      pumpProfileHeader(
        tester,
        ProfileBlocksView(
          blocks: ProfileBlock.listFrom([
            ProfileBlockFixtures.text(body: 'Hi $_image'),
          ]),
          options: ProfileBlockOptions(own: own),
        ),
      );

  testWidgets('an image in someone else\'s text loads only when tapped', (
    tester,
  ) async {
    await pumpBlocks(tester, own: false);
    expect(find.byType(CachedNetworkImage), findsNothing);
    expect(find.text('my shelf'), findsOneWidget);

    await tester.tap(find.byType(TapToLoadImage));
    await tester.pump();
    final image = tester.widget<CachedNetworkImage>(
      find.byType(CachedNetworkImage),
    );
    expect(image.imageUrl, 'https://example.com/shelf.png');
  });

  testWidgets('an image in your own text loads by itself', (tester) async {
    await pumpBlocks(tester, own: true);
    expect(find.byType(TapToLoadImage), findsNothing);
    expect(find.byType(CachedNetworkImage), findsOneWidget);
  });

  testWidgets('an image in someone else\'s bio loads only when tapped', (
    tester,
  ) async {
    await pumpProfileHeader(
      tester,
      const ProfileHeader(
        user: ProfileUser(username: 'jippi'),
        details: ProfileDetails(bio: 'Hi $_image'),
        bioImageBuilder: TapToLoadImage.builder,
      ),
    );
    expect(find.byType(CachedNetworkImage), findsNothing);
    expect(find.byType(TapToLoadImage), findsOneWidget);
  });
}
