import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/features/series/screens/full_screen_image_screen.dart';
import 'package:mangabaka_app/features/series/widgets/unblur_warning.dart';

class HoverableCoverItem extends StatefulWidget {
  final String? thumbnailUrl;
  final String title;
  final String? contentRating;

  // -1 when this cover has no image to open.
  final int viewerIndex;
  final List<String> viewerUrls;
  final List<String> viewerTitles;
  final List<String?> viewerNotes;

  const HoverableCoverItem({
    super.key,
    required this.thumbnailUrl,
    required this.title,
    this.contentRating,
    required this.viewerIndex,
    required this.viewerUrls,
    required this.viewerTitles,
    required this.viewerNotes,
  });

  @override
  State<HoverableCoverItem> createState() => _HoverableCoverItemState();
}

class _HoverableCoverItemState extends State<HoverableCoverItem> {
  bool _hovered = false;

  bool get _opens => widget.viewerIndex >= 0;

  String get _heroTag =>
      'cover_${widget.viewerIndex}_${widget.viewerUrls[widget.viewerIndex]}';

  Future<void> _open() async {
    final rating = widget.contentRating;
    if (rating != null &&
        WidgetUtils.isRatingBlurred(rating) &&
        !await confirmUnblur(context)) {
      return;
    }
    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => FullScreenImageScreen(
          imageUrls: widget.viewerUrls,
          initialIndex: widget.viewerIndex,
          heroTag: _heroTag,
          titles: widget.viewerTitles,
          notes: widget.viewerNotes,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final thumbnail = widget.thumbnailUrl;
    return MouseRegion(
      cursor: _opens ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: _opens ? _open : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: _hovered && _opens
                      ? Border.all(
                          color: context.colors.accent.withValues(alpha: 0.6),
                          width: 2,
                        )
                      : Border.all(color: Colors.transparent, width: 2),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: _opens && thumbnail != null
                      ? Hero(
                          tag: _heroTag,
                          child: ListenableBuilder(
                            listenable: SettingsManager(),
                            builder: (context, _) {
                              final isBlurred =
                                  widget.contentRating != null &&
                                  SettingsManager().blurredContentRatings
                                      .contains(
                                        widget.contentRating!.toLowerCase(),
                                      );
                              return WidgetUtils.networkImage(
                                url: thumbnail,
                                fit: BoxFit.cover,
                                memCacheWidth: WidgetUtils.decodeWidth(
                                  context,
                                  150,
                                ),
                                blurred: isBlurred,
                              );
                            },
                          ),
                        )
                      : ColoredBox(
                          color: context.colors.surface,
                          child: const Icon(Icons.broken_image_rounded),
                        ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                widget.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.sans(
                  color: context.colors.text,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
