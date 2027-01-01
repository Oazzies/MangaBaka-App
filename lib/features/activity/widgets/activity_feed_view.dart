import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/exceptions/error_messages.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/design/mb_refresh_indicator.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';
import 'package:mangabaka_app/features/activity/controllers/activity_feed_controller.dart';
import 'package:mangabaka_app/features/activity/models/activity_card.dart';
import 'package:mangabaka_app/features/activity/widgets/activity_card_list.dart';

/// Pages [controller] as it scrolls and refreshes it on a pull; the owner starts the first load.
class ActivityFeedView extends StatefulWidget {
  final ActivityFeedController controller;
  final double padding;
  final String emptyKey;

  /// Above the cards once the first page is in.
  final WidgetBuilder? header;

  /// Slivers, like what [cards] builds.
  final Widget skeleton;
  final Widget Function(List<ActivityCard> cards) cards;

  const ActivityFeedView({
    super.key,
    required this.controller,
    this.padding = AppConstants.horizontalPadding,
    this.emptyKey = 'activity_empty',
    this.header,
    this.skeleton = const SliverActivitySkeletons(),
    this.cards = _mixedFeed,
  });

  static Widget _mixedFeed(List<ActivityCard> cards) =>
      SliverActivityCards(cards: cards);

  @override
  State<ActivityFeedView> createState() => _ActivityFeedViewState();
}

class _ActivityFeedViewState extends State<ActivityFeedView> {
  static const double _loadAhead = 700;

  final ScrollController _scroll = ScrollController();
  bool _pulling = false;

  ActivityFeedController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_maybeLoadMore);
    _controller.addListener(_afterChange);
  }

  @override
  void didUpdateWidget(covariant ActivityFeedView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller == widget.controller) return;
    oldWidget.controller.removeListener(_afterChange);
    widget.controller.addListener(_afterChange);
  }

  @override
  void dispose() {
    _controller.removeListener(_afterChange);
    _scroll.dispose();
    super.dispose();
  }

  /// A first page shorter than the screen never scrolls, so nothing else would ask for more.
  void _afterChange() {
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeLoadMore());
  }

  void _maybeLoadMore() {
    if (!mounted || !_scroll.hasClients || _controller.error != null) return;
    final p = _scroll.position;
    if (!p.hasContentDimensions) return;
    if (p.maxScrollExtent - p.pixels < _loadAhead) _controller.loadMore();
  }

  Future<void> _pull() async {
    setState(() => _pulling = true);
    try {
      await _controller.refresh();
    } finally {
      if (mounted) setState(() => _pulling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pad = widget.padding;
    return MbRefreshIndicator(
      color: context.colors.accent,
      backgroundColor: context.colors.surface,
      onRefresh: _pull,
      child: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) => CustomScrollView(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: pad),
              sliver: SliverToBoxAdapter(
                child: SizedBox(
                  height: 8,
                  child: Center(
                    child: _controller.refreshing && !_pulling
                        ? LinearProgressIndicator(
                            minHeight: 2,
                            color: context.colors.accent,
                            backgroundColor: Colors.transparent,
                            borderRadius: BorderRadius.circular(1),
                          )
                        : null,
                  ),
                ),
              ),
            ),
            if (widget.header case final header?
                when !_controller.initialLoading)
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: pad),
                sliver: SliverToBoxAdapter(child: header(context)),
              ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(pad, 0, pad, 8),
              sliver: _content(context),
            ),
            SliverToBoxAdapter(child: _footer(context)),
          ],
        ),
      ),
    );
  }

  Widget _content(BuildContext context) {
    final cards = _controller.cards;
    if (_controller.initialLoading) {
      return widget.skeleton;
    }
    if (cards.isEmpty && _controller.error == null) {
      return SliverToBoxAdapter(
        child: _Message(
          text: LocalizationService().translate(widget.emptyKey),
          icon: Icons.history_rounded,
        ),
      );
    }
    return widget.cards(cards);
  }

  Widget _footer(BuildContext context) {
    final error = _controller.error;
    if (error != null) {
      final l10n = LocalizationService();
      return _Message(
        text: ErrorMessages.describe(error, l10n),
        action: TextButton(
          onPressed: _controller.retry,
          child: Text(l10n.translate('retry')),
        ),
      );
    }
    if (_controller.loading &&
        !_controller.refreshing &&
        _controller.cards.isNotEmpty) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: MbSpinner()),
      );
    }
    return const SizedBox(height: 40);
  }
}

class _Message extends StatelessWidget {
  final String text;
  final IconData? icon;
  final Widget? action;

  const _Message({required this.text, this.icon, this.action});

  @override
  Widget build(BuildContext context) {
    final muted = context.colors.textMuted;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      child: Column(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 44, color: muted),
            const SizedBox(height: 12),
          ],
          Text(
            text,
            textAlign: TextAlign.center,
            style: AppTypography.sans(color: muted, fontSize: 14),
          ),
          ?action,
        ],
      ),
    );
  }
}
