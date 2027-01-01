import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:mangabaka_app/core/exceptions/error_messages.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/app_snack_bar.dart';
import 'package:mangabaka_app/core/widgets/design/mb_button.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';
import 'package:mangabaka_app/features/profile/models/year_in_review.dart';
import 'package:mangabaka_app/features/profile/widgets/year_in_review/year_in_review_image.dart';

/// Hands the picture over. True once it went somewhere, false when that was called off.
typedef ImageHandOver =
    Future<bool> Function(String fileName, Uint8List png, Rect? origin);

/// Shows the picture exactly as it leaves the app, and hands it over on the button.
class YearInReviewShareSheet extends StatefulWidget {
  final YearInReview review;
  final Future<YearHighlights> Function() shareable;
  final String username;
  final String Function(String genre) genreLabel;

  /// Saves a file, where the system has no share menu.
  final bool saves;
  final ImageHandOver handOver;

  const YearInReviewShareSheet({
    super.key,
    required this.review,
    required this.shareable,
    required this.username,
    required this.genreLabel,
    required this.saves,
    required this.handOver,
  });

  @override
  State<YearInReviewShareSheet> createState() => _YearInReviewShareSheetState();
}

class _YearInReviewShareSheetState extends State<YearInReviewShareSheet> {
  /// 1080 × 1920.
  static const double _pixelRatio = 3;
  static const Duration _coverTimeout = Duration(seconds: 15);

  final GlobalKey _picture = GlobalKey();
  final GlobalKey _button = GlobalKey();
  YearHighlights? _shown;
  Object? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _prepare());
  }

  Future<void> _prepare() async {
    if (!mounted) return;
    setState(() => _error = null);
    try {
      final shown = await widget.shareable();
      if (!mounted) return;
      await Future.wait([
        _load(YearInReviewImage.logo),
        for (final s in shown.rated)
          if (s.series.coverUrl.isNotEmpty)
            _load(YearInReviewImage.coverOf(s.series)),
      ]);
      if (mounted) setState(() => _shown = shown);
    } catch (e, st) {
      LoggingService.logger.warning('Year in review has no picture', e, st);
      if (mounted) setState(() => _error = e);
    }
  }

  /// One that fails or takes too long shows its title instead.
  Future<void> _load(ImageProvider image) => precacheImage(
    image,
    context,
    onError: (e, st) =>
        LoggingService.logger.warning('Cover missing from picture', e, st),
  ).timeout(_coverTimeout, onTimeout: () {});

  Future<void> _handOver() async {
    setState(() => _busy = true);
    try {
      final boundary =
          _picture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: _pixelRatio);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final name = 'mangabaka-${widget.review.year}-in-review.png';
      final done = await widget.handOver(
        name,
        png!.buffer.asUint8List(),
        _buttonArea(),
      );
      if (!mounted) return;
      if (done) {
        if (widget.saves) {
          AppSnackBar.show(
            context,
            LocalizationService()
                .translate('transfer_saved')
                .replaceAll('{name}', name),
          );
        }
        Navigator.of(context).pop();
        return;
      }
    } catch (e, st) {
      LoggingService.logger.warning('Year in review was not shared', e, st);
      if (!mounted) return;
      AppSnackBar.show(context, ErrorMessages.describe(e), isError: true);
    }
    setState(() => _busy = false);
  }

  /// An iPad points its share menu at it.
  Rect? _buttonArea() {
    final box = _button.currentContext?.findRenderObject();
    return box is RenderBox ? box.localToGlobal(Offset.zero) & box.size : null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    final c = context.colors;
    final shown = _shown;
    final error = _error;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: FittedBox(
                child: DecoratedBox(
                  position: DecorationPosition.foreground,
                  decoration: BoxDecoration(
                    border: Border.all(color: c.border),
                  ),
                  child: SizedBox.fromSize(
                    size: YearInReviewImage.size,
                    child: shown != null
                        ? RepaintBoundary(
                            key: _picture,
                            child: YearInReviewImage(
                              review: widget.review,
                              shown: shown,
                              username: widget.username,
                              genreLabel: widget.genreLabel,
                            ),
                          )
                        : Center(
                            child: error == null
                                ? const MbSpinner()
                                : Padding(
                                    padding: const EdgeInsets.all(24),
                                    child: Text(
                                      ErrorMessages.describe(error),
                                      textAlign: TextAlign.center,
                                      style: AppTypography.sans(
                                        color: c.textMuted,
                                        fontSize: 16,
                                      ),
                                    ),
                                  ),
                          ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            MbPrimaryButton(
              key: _button,
              label: l10n.translate(
                error != null
                    ? 'retry'
                    : widget.saves
                    ? 'save'
                    : 'share',
              ),
              icon: error != null
                  ? Icons.refresh_rounded
                  : widget.saves
                  ? Icons.download_rounded
                  : Icons.share_rounded,
              busy: _busy || (shown == null && error == null),
              onPressed: error != null ? _prepare : _handOver,
            ),
          ],
        ),
      ),
    );
  }
}
