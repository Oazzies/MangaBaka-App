import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/utils/latest_request.dart';
import 'package:mangabaka_app/core/widgets/mb_reveal.dart';
import 'package:mangabaka_app/features/profile/mixins/profile_data_mixin.dart';
import 'package:mangabaka_app/features/profile/screens/year_in_review_screen.dart';
import 'package:mangabaka_app/features/profile/services/year_in_review_service.dart';
import 'package:mangabaka_app/features/profile/widgets/year_in_review/year_in_review_tile.dart';

/// Puts last year's review on the profile for the first weeks of the new one.
mixin YearInReviewOwner<T extends StatefulWidget> on ProfileDataMixin<T> {
  final LatestRequest _featuredRequest = LatestRequest();
  int? _featuredYear;

  Widget get featuredYearInReview => MbReveal(
    child: switch (_featuredYear) {
      final year? => Padding(
        padding: const EdgeInsets.only(top: 16),
        child: YearInReviewTile(
          year: year,
          featured: true,
          onTap: () => YearInReviewScreen.open(context, year),
        ),
      ),
      null => null,
    },
  );

  @override
  void initState() {
    super.initState();
    _featuredYear = getIt<YearInReviewService>().featuredNow;
  }

  @override
  void loadProfileData() {
    super.loadProfileData();
    _findFeatured();
  }

  @override
  Future<void> bootstrap() async {
    await super.bootstrap();
    if (mounted && profile != null) await _findFeatured();
  }

  @override
  void clearProfileData() {
    super.clearProfileData();
    _featuredRequest.invalidate();
    _featuredYear = null;
  }

  Future<void> _findFeatured() async {
    final ticket = _featuredRequest.begin();
    try {
      final year = await getIt<YearInReviewService>().featured();
      if (!mounted || !_featuredRequest.isCurrent(ticket)) return;
      if (year != _featuredYear) setState(() => _featuredYear = year);
    } catch (e, st) {
      LoggingService.logger.warning('No year in review to feature', e, st);
    }
  }
}
