import 'package:mangabaka_app/features/transfer/models/account_snapshot.dart';

class ReviewOutcome {
  const ReviewOutcome({
    this.account,
    this.done = 0,
    this.failed = 0,
    this.movedOn = 0,
    this.error,
  });

  /// The account as it was left, or null when it could not be read back.
  final AccountSnapshot? account;
  final int done;
  final int failed;

  /// Changed on the account after the review, so left alone.
  final int movedOn;
  final Object? error;
}
