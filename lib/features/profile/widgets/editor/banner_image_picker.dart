import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/widgets/adaptive_form.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/models/series_cover.dart';
import 'package:mangabaka_app/features/series/services/series_service.dart';
import 'package:mangabaka_app/features/series/services/series_search_service.dart';
import 'package:mangabaka_app/features/stacks/widgets/stack_series_picker.dart';

/// Search a series, then pick one of its images (banners first) to become the banner.
Future<SeriesCover?> showBannerImagePicker(
  BuildContext context, {
  required SeriesSearchService search,
  required SeriesService series,
}) {
  final title = LocalizationService().translate('profile_edit_pick_image');
  return showAdaptiveForm<SeriesCover>(
    context: context,
    title: title,
    scrollable: false,
    builder: (context) => BannerPickerFrame(
      title: title,
      child: _BannerImagePicker(search: search, series: series),
    ),
  );
}

/// A page on phones, a titled dialog body elsewhere, like the stack series picker.
class BannerPickerFrame extends StatelessWidget {
  static const double _dialogHeight = 640;

  final String title;
  final Widget child;

  const BannerPickerFrame({
    super.key,
    required this.title,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    if (AdaptiveFormPage.isPage(context)) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: child,
      );
    }
    return SizedBox(
      height: _dialogHeight,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: AppTypography.sans(
                      color: context.colors.text,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(LocalizationService().translate('cancel')),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

class _BannerImagePicker extends StatefulWidget {
  final SeriesSearchService search;
  final SeriesService series;

  const _BannerImagePicker({required this.search, required this.series});

  @override
  State<_BannerImagePicker> createState() => _BannerImagePickerState();
}

class _BannerImagePickerState extends State<_BannerImagePicker> {
  Series? _series;
  Future<List<SeriesCover>>? _images;

  void _open(Series s) => setState(() {
    _series = s;
    _images = widget.series.fetchSeriesCovers(s.id).then(_usable);
  });

  /// Only images with an id can be sent, and only ratings the user lets through are offered.
  static List<SeriesCover> _usable(List<SeriesCover> images) {
    final allowed = SettingsManager().contentPreferences.where(
      (r) => r.isNotEmpty,
    );
    final out = [
      for (final i in images)
        if (i.id != null &&
            i.url != null &&
            (allowed.isEmpty || allowed.contains(i.contentRating)))
          i,
    ];
    out.sort(
      (a, b) => (a.type == 'banner' ? 0 : 1) - (b.type == 'banner' ? 0 : 1),
    );
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final series = _series;
    if (series == null) {
      return StackSeriesSearch(
        searchService: widget.search,
        isAdded: (_) => false,
        autofocus: true,
        onToggle: _open,
      );
    }
    final c = context.colors;
    final l10n = LocalizationService();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              icon: Icon(Icons.arrow_back_rounded, color: c.text),
              onPressed: () => setState(() => _series = null),
            ),
            Expanded(
              child: Text(
                series.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.sans(
                  color: c.text,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Expanded(
          child: FutureBuilder<List<SeriesCover>>(
            future: _images,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Center(child: MbSpinner());
              }
              final images = snap.data ?? const <SeriesCover>[];
              if (images.isEmpty) {
                return Center(
                  child: Text(
                    l10n.translate(
                      snap.hasError
                          ? 'error_network'
                          : 'profile_edit_pick_no_images',
                    ),
                    textAlign: TextAlign.center,
                    style: AppTypography.sans(
                      color: c.textMuted,
                      fontSize: 13.5,
                    ),
                  ),
                );
              }
              return GridView.builder(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 140,
                  childAspectRatio: 0.7,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                ),
                itemCount: images.length,
                itemBuilder: (context, i) => _ImageTile(image: images[i]),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ImageTile extends StatelessWidget {
  static const double _width = 140;

  final SeriesCover image;

  const _ImageTile({required this.image});

  @override
  Widget build(BuildContext context) {
    final px = WidgetUtils.decodeWidth(context, _width);
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Material(
        color: context.colors.surfaceRaised,
        child: InkWell(
          onTap: () => Navigator.of(context).pop(image),
          child: WidgetUtils.networkImage(
            url: image.urlX350 ?? image.urlX250 ?? image.url!,
            fit: BoxFit.cover,
            memCacheWidth: px,
            blurred: WidgetUtils.isRatingBlurred(image.contentRating ?? ''),
          ),
        ),
      ),
    );
  }
}
