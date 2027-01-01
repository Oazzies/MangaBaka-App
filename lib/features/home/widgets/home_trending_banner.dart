import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/utils/widget_utils.dart';
import 'package:mangabaka_app/core/widgets/cover_preloader.dart';
import 'package:mangabaka_app/core/widgets/derived_layout_builder.dart';
import 'package:mangabaka_app/core/widgets/design/mb_cover.dart';
import 'package:mangabaka_app/core/widgets/design/mb_rating_stars.dart';
import 'package:mangabaka_app/core/widgets/design/mb_skeleton.dart';
import 'package:mangabaka_app/features/home/widgets/home_load_failed.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';
import 'package:mangabaka_app/features/series/utils/series_labels.dart';
import 'package:mangabaka_app/shared/transitions/app_transitions.dart';

part 'home_trending_slide_part.dart';

/// One banner that turns through the top of the trending list, by itself until it is swiped.
class HomeTrendingBanner extends StatefulWidget {
  final List<Series> series;
  final bool loading;

  /// Given when the last load failed.
  final VoidCallback? onRetry;

  const HomeTrendingBanner({
    super.key,
    required this.series,
    required this.loading,
    this.onRetry,
  });

  static const int count = 10;
  static const Duration dwell = Duration(seconds: 7);

  static const double _height = 226;
  static const double _inset = 16;
  static const double _coverWidth = 129;

  static double heightOf(BuildContext context) =>
      _height *
      (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(1.0, 2.0);

  @override
  State<HomeTrendingBanner> createState() => _HomeTrendingBannerState();
}

class _HomeTrendingBannerState extends State<HomeTrendingBanner> {
  /// Far from either end, so the banner turns both ways without one.
  static const int _origin = 100000;

  final PageController _pages = PageController(initialPage: _origin);
  Timer? _turn;
  bool _swiped = false;
  bool _moves = false;

  late List<Series> _shown = _top();

  List<Series> _top() =>
      widget.series.take(HomeTrendingBanner.count).toList(growable: false);

  int _indexOf(int page) => (page - _origin) % _shown.length;

  double get _page => _pages.hasClients && _pages.position.haveDimensions
      ? _pages.page!
      : _pages.initialPage.toDouble();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _moves =
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context);
    _arm();
  }

  @override
  void didUpdateWidget(HomeTrendingBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = _top();
    final changed =
        next.map((s) => s.id).join(',') != _shown.map((s) => s.id).join(',');
    _shown = next;
    if (!changed) return;
    if (_pages.hasClients) _pages.jumpToPage(_origin);
    _arm();
  }

  @override
  void dispose() {
    _turn?.cancel();
    _pages.dispose();
    super.dispose();
  }

  void _arm() {
    _turn?.cancel();
    if (!_moves || _swiped || _shown.length < 2) return;
    _turn = Timer(HomeTrendingBanner.dwell, _advance);
  }

  void _advance() {
    if (!mounted || !_pages.hasClients) return;
    if (_isOnScreen) {
      _pages.nextPage(
        duration: const Duration(milliseconds: 520),
        curve: AppMotion.emphasized,
      );
    }
    _arm();
  }

  bool get _isOnScreen {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return false;
    final top = box.localToGlobal(Offset.zero).dy;
    return top + box.size.height > kToolbarHeight &&
        top < MediaQuery.sizeOf(context).height;
  }

  bool _onScroll(ScrollStartNotification n) {
    if (n.dragDetails != null) {
      _swiped = true;
      _turn?.cancel();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final height = HomeTrendingBanner.heightOf(context);
    if (_shown.isEmpty && !widget.loading) {
      final onRetry = widget.onRetry;
      if (onRetry != null) {
        return SizedBox(
          height: height,
          child: HomeLoadFailed(onRetry: onRetry),
        );
      }
      return SizedBox(
        height: height,
        child: Center(
          child: Text(
            LocalizationService().translate('no_results'),
            style: AppTypography.sans(
              color: context.colors.textMuted,
              fontSize: 13,
            ),
          ),
        ),
      );
    }
    return Container(
      height: height,
      margin: const EdgeInsets.symmetric(
        horizontal: AppConstants.horizontalPadding,
      ),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(AppConstants.cardRadius),
      ),
      child: _shown.isEmpty
          ? const _SlideSkeleton()
          : MbEntrance(child: _banner(context)),
    );
  }

  Widget _banner(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      AnimatedBuilder(
        animation: _pages,
        builder: (context, _) {
          final page = _page;
          return _Backdrop(
            url: _shown[_indexOf(page.floor())].coverUrl,
            next: _shown[_indexOf(page.floor() + 1)].coverUrl,
            progress: page - page.floorToDouble(),
          );
        },
      ),
      NotificationListener<ScrollStartNotification>(
        onNotification: _onScroll,
        child: CoverPreloader(
          urls: [for (final s in _shown) s.coverUrl],
          // The pages have no end, so their offset does not say which cover is next.
          itemExtent: double.maxFinite,
          coverWidth: HomeTrendingBanner._coverWidth,
          child: PageView.builder(
            key: const PageStorageKey('home_trending'),
            controller: _pages,
            itemBuilder: (context, page) {
              final index = _indexOf(page);
              return _Slide(series: _shown[index], rank: index + 1);
            },
          ),
        ),
      ),
      Positioned(
        left: HomeTrendingBanner._inset,
        bottom: HomeTrendingBanner._inset,
        child: IgnorePointer(
          child: AnimatedBuilder(
            animation: _pages,
            builder: (context, _) => _Dots(
              count: _shown.length,
              at: (_page - _origin) % _shown.length,
            ),
          ),
        ),
      ),
    ],
  );
}
