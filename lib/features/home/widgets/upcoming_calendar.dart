import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/derived_layout_builder.dart';
import 'package:mangabaka_app/core/widgets/design/mb_button.dart';
import 'package:mangabaka_app/core/widgets/design/mb_pill.dart';
import 'package:mangabaka_app/core/widgets/design/mb_refresh_indicator.dart';
import 'package:mangabaka_app/core/widgets/design/mb_skeleton.dart';
import 'package:mangabaka_app/features/browse/widgets/results/load_more_footer.dart';
import 'package:mangabaka_app/features/home/controllers/upcoming_controller.dart';
import 'package:mangabaka_app/features/home/models/upcoming_data.dart';
import 'package:mangabaka_app/features/home/models/upcoming_release.dart';
import 'package:mangabaka_app/features/home/widgets/upcoming_day_label.dart';
import 'package:mangabaka_app/features/home/widgets/upcoming_day_strip.dart';
import 'package:mangabaka_app/features/home/widgets/upcoming_release_row.dart';
import 'package:mangabaka_app/features/series/models/series_work.dart';

part 'upcoming_calendar_list_part.dart';
part 'upcoming_calendar_skeleton_part.dart';

/// The day strip and the releases under it, which move together.
class UpcomingCalendar extends StatefulWidget {
  final UpcomingController controller;

  /// Where the list opens, once that day is loaded.
  final DateTime? initialDay;

  /// Shown above the strip, or beside it when there is room.
  final Widget libraryToggle;

  final ValueChanged<UpcomingRelease> onOpenRelease;
  final ValueChanged<SeriesWork> onOpenWork;

  const UpcomingCalendar({
    super.key,
    required this.controller,
    required this.libraryToggle,
    required this.onOpenRelease,
    required this.onOpenWork,
    this.initialDay,
  });

  static const double _toggleWidth = 280;
  static const double _besideWidth = 600;
  static const double _columnWidth = 360;

  @override
  State<UpcomingCalendar> createState() => _UpcomingCalendarState();
}

class _UpcomingCalendarState extends State<UpcomingCalendar> {
  final ScrollController _scroll = ScrollController();
  final ValueNotifier<int> _current = ValueNotifier(0);
  _Layout _layout = const _Layout.empty();
  late DateTime? _pendingDay = widget.initialDay;
  late Object _view = _viewOf(widget.controller);

  /// A tapped day stays marked while the list travels to it, or cannot quite reach it.
  bool _travelling = false;

  static Object _viewOf(UpcomingController c) =>
      (c.onlyLibrary, c.query, c.filter);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_followScroll);
    widget.controller.addListener(_onChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    _scroll.dispose();
    _current.dispose();
    super.dispose();
  }

  void _onChanged() {
    final view = _viewOf(widget.controller);
    if (view == _view) return;
    _view = view;
    _pendingDay = null;
    _current.value = 0;
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _followScroll() {
    if (_travelling) return;
    _current.value = _layout.dayAt(_scroll.offset);
  }

  Future<void> _goToDay(int index) async {
    _pendingDay = null;
    _current.value = index;
    if (!_scroll.hasClients) return;
    _travelling = true;
    await _scroll.animateTo(
      _layout.dayOffsets[index].clamp(0, _scroll.position.maxScrollExtent),
      duration: AppMotion.slow,
      curve: AppMotion.emphasized,
    );
    if (mounted) _travelling = false;
  }

  void _openPendingDay() {
    final wanted = _pendingDay;
    if (!mounted || wanted == null || !_scroll.hasClients) return;
    final index = _layout.days.indexWhere((d) => d.day == wanted);
    if (index < 0) return;
    final offset = _layout.dayOffsets[index];
    final end = _scroll.position.maxScrollExtent;
    _pendingDay = null;
    _scroll.jumpTo(offset.clamp(0, end));
    _current.value = index;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) => DerivedLayoutBuilder<(bool, int)>(
      derive: (constraints) => (
        constraints.maxWidth >= UpcomingCalendar._besideWidth,
        (constraints.maxWidth / UpcomingCalendar._columnWidth).floor().clamp(
          1,
          3,
        ),
      ),
      builder: (context, shape) => _build(context, shape.$1, shape.$2),
    ),
  );

  Widget _build(BuildContext context, bool beside, int columns) {
    final controller = widget.controller;
    final days = controller.days;
    _layout = _Layout.of(context, days, columns);
    if (_pendingDay != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openPendingDay());
    }

    final waiting = controller.firstLoad;
    final strip = waiting
        ? const _StripSkeleton()
        : UpcomingDayStrip(
            days: [for (final d in days) d.day],
            current: _current,
            onTap: _goToDay,
          );
    const pad = AppConstants.horizontalPadding;
    return Column(
      children: [
        if (beside)
          Row(
            children: [
              const SizedBox(width: pad),
              SizedBox(
                width: UpcomingCalendar._toggleWidth,
                child: widget.libraryToggle,
              ),
              Expanded(child: strip),
            ],
          )
        else ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(pad, 6, pad, 0),
            child: widget.libraryToggle,
          ),
          const SizedBox(height: 10),
          strip,
        ],
        const SizedBox(height: 8),
        Expanded(
          child: waiting
              ? _ListSkeleton(columns: columns)
              : MbRefreshIndicator(
                  onRefresh: controller.refresh,
                  child: _CalendarList(
                    controller: controller,
                    scroll: _scroll,
                    layout: _layout,
                    onOpenRelease: widget.onOpenRelease,
                    onOpenWork: widget.onOpenWork,
                  ),
                ),
        ),
      ],
    );
  }
}
