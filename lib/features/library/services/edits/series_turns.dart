/// Writes for one series go out one at a time: they carry absolute values, and two requests in
/// flight can land out of order and leave the server behind the local copy.
class SeriesTurns {
  final Map<String, Future<void>> _turns = {};

  Future<T> run<T>(String seriesId, Future<T> Function() send) {
    final previous = _turns[seriesId] ?? Future<void>.value();
    final run = previous.then((_) => send());
    final settled = run.then<void>((_) {}, onError: (Object _) {});
    _turns[seriesId] = settled;
    settled.whenComplete(() {
      if (identical(_turns[seriesId], settled)) _turns.remove(seriesId);
    });
    return run;
  }

  /// Completes when everything asked for until now had its turn.
  Future<void> get idle => Future.wait(_turns.values.toList());
}
