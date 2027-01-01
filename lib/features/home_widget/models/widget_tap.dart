/// What the taps on one series of the widget come to.
class WidgetTap {
  const WidgetTap({
    required this.seriesId,
    required this.account,
    required this.isVolume,
    required this.value,
  });

  final String seriesId;
  final String? account;
  final bool isVolume;

  /// The chapter or volume to end up at.
  final int value;

  static WidgetTap? fromMap(Object? raw) => switch (raw) {
    {
      'id': final String id,
      'isVolume': final bool isVolume,
      'value': final int value,
    } =>
      WidgetTap(
        seriesId: id,
        account: raw['account'] as String?,
        isVolume: isVolume,
        value: value,
      ),
    _ => null,
  };
}

/// Where a tap on the widget leads in the app: a series, or else the library.
class WidgetTarget {
  const WidgetTarget({this.seriesId, this.isFinished = false});

  final String? seriesId;

  /// At the last chapter, where the app asks whether the series is completed.
  final bool isFinished;

  static WidgetTarget? fromMap(Object? raw) => raw is! Map
      ? null
      : WidgetTarget(
          seriesId: raw['id'] as String?,
          isFinished: raw['isFinished'] == true,
        );
}
