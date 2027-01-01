import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/adaptive_sheet.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/profile/models/profile_details.dart';
import 'package:mangabaka_app/features/profile/models/year_in_review.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/profile/services/year_in_review_service.dart';
import 'package:mangabaka_app/features/profile/widgets/year_in_review/year_in_review_share_sheet.dart';
import 'package:mangabaka_app/features/profile/widgets/year_in_review/year_in_review_tile.dart';
import 'package:mangabaka_app/features/series/services/metadata_service.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

Future<void> shareYearInReview(BuildContext context, YearInReview review) {
  final profile = getIt<ProfileAuthService>().cachedProfile;
  final service = getIt<YearInReviewService>();
  final saves = DesktopLayout.isDesktopPlatform;
  return showAdaptiveSheet<void>(
    context: context,
    backgroundColor: context.colors.surface,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 440),
    builder: (_) => YearInReviewShareSheet(
      review: review,
      shareable: () => service.shareable(review),
      username: profile == null
          ? ''
          : ProfileUser.fromSession(profile).shownName,
      genreLabel: getIt<MetadataService>().getGenreLabel,
      saves: saves,
      handOver: saves
          ? _save
          : (name, png, origin) =>
                _share(name, png, origin, yearInReviewTitle(review.year)),
    ),
  );
}

Future<bool> _save(String name, Uint8List png, Rect? _) async =>
    await FilePicker.saveFile(
      fileName: name,
      bytes: png,
      mimeType: 'image/png',
    ) !=
    null;

Future<bool> _share(
  String name,
  Uint8List png,
  Rect? origin,
  String title,
) async {
  final file = File(p.join((await getTemporaryDirectory()).path, name));
  await file.writeAsBytes(png, flush: true);
  final result = await SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path, mimeType: 'image/png')],
      subject: title,
      sharePositionOrigin: origin,
    ),
  );
  return result.status != ShareResultStatus.dismissed;
}
