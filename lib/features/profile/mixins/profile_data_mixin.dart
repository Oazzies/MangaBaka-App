import 'dart:async';
import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/exceptions/error_messages.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/utils/latest_request.dart';
import 'package:mangabaka_app/core/widgets/app_snack_bar.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/profile/controllers/profile_header_controller.dart';
import 'package:mangabaka_app/features/profile/models/mb_profile.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/profile/services/snapshot_service.dart';
import 'package:mangabaka_app/features/profile/services/statistics_service.dart';

class SnapshotFeed {
  final String sortBy;

  SnapshotFeed(this.sortBy);

  final List<LibraryEntry> entries = [];
  bool loading = false;
  bool hasMore = true;
  int page = 1;
  final LatestRequest _request = LatestRequest();

  void reset() {
    _request.invalidate();
    entries.clear();
    loading = false;
    hasMore = true;
    page = 1;
  }
}

mixin ProfileDataMixin<T extends StatefulWidget> on State<T> {
  ProfileAuthService get auth;
  LibraryService get libraryService;
  StatisticsService get statisticsService;
  SnapshotService get snapshotService;
  ProfileHeaderController get header;

  bool get includeStatisticHighlights => false;

  bool loading = true;
  String? error;
  MbProfile? profile;

  LibraryStatistics statistics = StatisticsService.empty;
  LibraryTotals get totals => statistics.totals;

  /// False until the first answer, or its failure.
  bool statisticsSettled = false;
  final LatestRequest _statisticsRequest = LatestRequest();

  final SnapshotFeed changedFeed = SnapshotFeed('updated_at_desc');
  final SnapshotFeed addedFeed = SnapshotFeed('created_at_desc');

  List<LibraryEntry> get recentlyChanged => changedFeed.entries;
  List<LibraryEntry> get recentlyAdded => addedFeed.entries;
  bool get isLoadingChanged => changedFeed.loading;
  bool get isLoadingAdded => addedFeed.loading;
  bool get hasMoreChanged => changedFeed.hasMore;
  bool get hasMoreAdded => addedFeed.hasMore;

  Future<void> fetchStatistics() async {
    final ticket = _statisticsRequest.begin();
    try {
      final next = await statisticsService.getStatistics(
        contentPreferences: SettingsManager().contentPreferences,
        highlights: includeStatisticHighlights,
      );
      if (!mounted || !_statisticsRequest.isCurrent(ticket)) return;
      setState(() {
        statistics = next;
        statisticsSettled = true;
      });
    } catch (e, st) {
      LoggingService.logger.warning('Profile statistics failed to load', e, st);
      if (!mounted || !_statisticsRequest.isCurrent(ticket)) return;
      setState(() => statisticsSettled = true);
    }
  }

  Future<void> fetchRecentlyChanged({bool initial = false}) =>
      _fetchFeed(changedFeed, initial: initial);

  Future<void> fetchRecentlyAdded({bool initial = false}) =>
      _fetchFeed(addedFeed, initial: initial);

  /// An initial load restarts at page one and wins over any page still in flight.
  Future<void> _fetchFeed(SnapshotFeed feed, {required bool initial}) async {
    if (!initial && (feed.loading || !feed.hasMore)) return;
    final ticket = feed._request.begin();
    final page = initial ? 1 : feed.page;
    setState(() => feed.loading = true);

    try {
      final entries = await snapshotService.fetchSnapshot(
        sortBy: feed.sortBy,
        page: page,
      );
      if (!mounted || !feed._request.isCurrent(ticket)) return;
      setState(() {
        if (initial) feed.entries.clear();
        feed.entries.addAll(entries);
        feed.page = page + 1;
        feed.hasMore = entries.isNotEmpty;
        feed.loading = false;
      });
    } catch (e, st) {
      LoggingService.logger.warning('Snapshot ${feed.sortBy} failed', e, st);
      if (!mounted || !feed._request.isCurrent(ticket)) return;
      setState(() => feed.loading = false);
    }
  }

  void loadProfileData() {
    if (profile case final p?) header.load(p);
    fetchStatistics();
    fetchRecentlyChanged(initial: true);
    fetchRecentlyAdded(initial: true);
  }

  /// Call inside setState on sign-out, so the next account starts clean.
  void clearProfileData() {
    _statisticsRequest.invalidate();
    statistics = StatisticsService.empty;
    statisticsSettled = false;
    changedFeed.reset();
    addedFeed.reset();
    header.clear();
    profile = null;
    error = null;
    loading = false;
  }

  /// A profile already on screen stays there, also when this fails.
  Future<void> bootstrap() async {
    setState(() {
      loading = loading || profile == null;
      error = null;
    });

    try {
      final fetchedProfile = await auth.fetchProfile(forceRefresh: true);
      if (!mounted) return;
      setState(() => profile = fetchedProfile);
      unawaited(header.load(fetchedProfile));

      await fetchStatistics();
      await fetchRecentlyChanged(initial: true);
      await fetchRecentlyAdded(initial: true);

      if (mounted) setState(() => loading = false);

      // A big account's sync runs long; unawaited so sign-in and its toasts are not held up.
      unawaited(
        libraryService.performInitialSyncIfNeeded().catchError((Object e) {
          // Reported through the sync status.
        }),
      );
    } catch (e, st) {
      LoggingService.logger.severe('Failed to load profile', e, st);
      if (!mounted) return;
      final message = ErrorMessages.describe(e);
      final kept = profile != null;
      if (kept) AppSnackBar.show(context, message, isError: true);
      setState(() {
        error = kept ? null : message;
        loading = false;
      });
    }
  }

  Future<void> login() async {
    setState(() {
      loading = true;
      error = null;
    });

    try {
      await auth.login();
      await bootstrap();
    } on AuthCancelledException {
      if (mounted) setState(() => loading = false);
    } catch (e, st) {
      LoggingService.logger.severe('Login from profile failed', e, st);
      if (!mounted) return;
      setState(() {
        error = ErrorMessages.describe(e);
        loading = false;
      });
    }
  }
}
