/// What a reminder needs to know of a series in the library.
class ReminderSeries {
  final String id;
  final String state;
  final String title;
  final String coverUrl;
  final String contentRating;

  const ReminderSeries({
    required this.id,
    required this.state,
    this.title = '',
    this.coverUrl = '',
    this.contentRating = '',
  });
}
