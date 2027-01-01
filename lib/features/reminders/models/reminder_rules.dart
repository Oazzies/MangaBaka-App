import 'package:mangabaka_app/features/library/services/state_normalizer.dart';

/// Which series get a reminder, and which of those are named in it.
class ReminderRules {
  final Set<String> seriesOn;
  final Set<String> seriesOff;
  final Set<String> allowedRatings;
  final Set<String> blurredRatings;

  const ReminderRules({
    this.seriesOn = const {},
    this.seriesOff = const {},
    this.allowedRatings = const {},
    this.blurredRatings = const {},
  });

  static const Set<String> _states = {'reading', 'rereading', 'paused'};

  static bool isOnByDefault(String state) =>
      _states.contains(StateNormalizer.normalize(state));

  bool isOnFor(String seriesId, String state) =>
      !seriesOff.contains(seriesId) &&
      (seriesOn.contains(seriesId) || isOnByDefault(state));

  /// Like Home's upcoming releases: an unknown rating is kept.
  bool isAllowed(String rating) =>
      allowedRatings.isEmpty ||
      rating.isEmpty ||
      allowedRatings.contains(rating.toLowerCase());

  bool hidesTitle(String rating) =>
      blurredRatings.contains(rating.toLowerCase());
}
