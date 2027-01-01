import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/features/profile/controllers/reading_history_controller.dart';
import 'package:mangabaka_app/features/profile/mixins/profile_data_mixin.dart';
import 'package:mangabaka_app/features/profile/services/reading_history_service.dart';

/// Holds the monthly reading for the screen's life and reloads it with the profile.
mixin ReadingHistoryOwner<T extends StatefulWidget> on ProfileDataMixin<T> {
  ReadingHistoryController? _readingHistory;

  ReadingHistoryController get readingHistory => _readingHistory ??=
      ReadingHistoryController(getIt<ReadingHistoryService>());

  @override
  void loadProfileData() {
    super.loadProfileData();
    readingHistory.load();
  }

  @override
  Future<void> bootstrap() async {
    await super.bootstrap();
    if (mounted && profile != null) unawaited(readingHistory.load());
  }

  @override
  void clearProfileData() {
    super.clearProfileData();
    _readingHistory?.clear();
  }

  @override
  void dispose() {
    _readingHistory?.dispose();
    super.dispose();
  }
}
