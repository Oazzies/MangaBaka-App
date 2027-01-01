import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/app_snack_bar.dart';
import 'package:mangabaka_app/core/widgets/design/mb_icons.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';
import 'package:mangabaka_app/core/widgets/design/mb_screen_header.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/widgets/desktop_surfaces.dart';
import 'package:mangabaka_app/features/home/controllers/discovery_queue_controller.dart';
import 'package:mangabaka_app/features/home/widgets/discovery_queue_controls.dart';
import 'package:mangabaka_app/features/home/widgets/discovery_queue_states.dart';
import 'package:mangabaka_app/features/lists/widgets/sign_in_prompt.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/series/screens/series_detail_screen.dart';

class DiscoveryQueueScreen extends StatefulWidget {
  final DiscoveryQueueController? controller;

  /// Tests inject a light placeholder instead of standing up the whole detail screen.
  final Widget Function(BuildContext context, Series series)? previewBuilder;

  const DiscoveryQueueScreen({super.key, this.controller, this.previewBuilder});

  @override
  State<DiscoveryQueueScreen> createState() => _DiscoveryQueueScreenState();
}

class _DiscoveryQueueScreenState extends State<DiscoveryQueueScreen> {
  late final DiscoveryQueueController _controller;
  bool _ownsController = false;

  late String _selectedState;

  /// Every series brings its own page; this moves the rail along, and the keyboard with it.
  final _railKey = GlobalKey();

  final _pageFocus = FocusNode();
  FocusNode? _focused;

  static const List<String> _libraryStates = [
    'plan_to_read',
    'reading',
    'considering',
    'completed',
    'paused',
    'dropped',
  ];

  static const double _sidebarBreakpoint = 1200;

  @override
  void initState() {
    super.initState();
    _selectedState = SettingsManager().addLibraryDefaultTab;
    if (widget.controller != null) {
      _controller = widget.controller!;
    } else {
      _controller = DiscoveryQueueController();
      _ownsController = true;
      _controller.loadQueue();
    }
    FocusManager.instance.addListener(_onFocusChanged);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_onFocusChanged);
    if (_ownsController) {
      _controller.dispose();
    }
    _pageFocus.dispose();
    super.dispose();
  }

  /// When a control leaves, Flutter hands the keyboard to the one used before it. On the add
  /// button, Space would then add a series instead of skipping it, so the page takes it.
  void _onFocusChanged() {
    if (!_pageFocus.hasFocus) return;
    final before = _focused;
    _focused = FocusManager.instance.primaryFocus;
    if (before != null && (before.parent == null || !before.canRequestFocus)) {
      _pageFocus.requestFocus();
    }
  }

  Future<void> _addWithState(String state) async {
    final l10n = LocalizationService();
    try {
      final success = await _controller.addToLibrary(state);
      if (success && mounted) {
        AppSnackBar.show(context, l10n.translate('added_to_library'));
      }
    } catch (e, st) {
      LoggingService.logger.warning(
        'Failed to add discovery queue series to library',
        e,
        st,
      );
      if (mounted) {
        AppSnackBar.show(
          context,
          l10n.translate('failed_to_add'),
          isError: true,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = DesktopLayout.isActive(context);

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.space): () {
          if (!_controller.isLoading && !_controller.isCompleted) {
            _controller.skip();
          }
        },
        const SingleActivator(LogicalKeyboardKey.arrowRight): () {
          if (!_controller.isLoading && !_controller.isCompleted) {
            _controller.skip();
          }
        },
      },
      child: Focus(
        focusNode: _pageFocus,
        autofocus: true,
        child: Scaffold(
          backgroundColor: context.colors.background,
          appBar: isDesktop
              ? null
              : mbScreenAppBar(
                  title: LocalizationService().translate('discovery_queue'),
                ),
          body: SafeArea(
            child: ListenableBuilder(
              listenable: _controller,
              builder: (context, _) => _buildBody(context, isDesktop),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, bool isDesktop) {
    final l10n = LocalizationService();

    if (_controller.isLoading) {
      return const Center(child: MbSpinner());
    }

    if (_controller.isSignedOut) {
      return SignInPrompt(
        auth: _controller.auth,
        icon: MbIcons.compass,
        messageKey: 'discovery_queue_sign_in',
      );
    }

    if (_controller.errorMessage != null && _controller.queue.isEmpty) {
      return DiscoveryQueueErrorState(
        l10n: l10n,
        messageKey: _controller.errorMessage!,
        onRestart: _controller.restart,
      );
    }

    if (!_controller.isReady) {
      return DiscoveryQueueNotReadyState(l10n: l10n);
    }

    if (_controller.queue.isEmpty) {
      return DiscoveryQueueEmptyState(
        l10n: l10n,
        onRestart: _controller.restart,
      );
    }

    if (_controller.isCompleted) {
      return DiscoveryQueueCompletedState(
        l10n: l10n,
        reviewedCount: _controller.reviewedCount,
        addedCount: _controller.addedCount,
        onRestart: _controller.restart,
      );
    }

    final series = _controller.currentSeries;
    if (series == null) {
      return DiscoveryQueueEmptyState(
        l10n: l10n,
        onRestart: _controller.restart,
      );
    }

    return _buildQueueView(context, series, isDesktop, l10n);
  }

  Widget _buildQueueView(
    BuildContext context,
    Series series,
    bool isDesktop,
    LocalizationService l10n,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final showRail = constraints.maxWidth >= _sidebarBreakpoint;

        final preview =
            widget.previewBuilder?.call(context, series) ??
            SeriesDetailScreen(
              key: ValueKey(series.id),
              series: series,
              embedded: true,
              rightRail: showRail
                  ? DiscoveryQueueControlCard(
                      key: _railKey,
                      l10n: l10n,
                      currentIndex: _controller.currentIndex,
                      totalCount: _controller.totalCount,
                      progress: _controller.progress,
                      selectedState: _selectedState,
                      states: _libraryStates,
                      busy: _controller.isActionInProgress,
                      onAdd: () => _addWithState(_selectedState),
                      onStateSelected: (state) =>
                          setState(() => _selectedState = state),
                      onSkip: _controller.skip,
                      onNotInterested: _controller.markNotInterested,
                    )
                  : null,
            );

        final atBottom = !isDesktop;
        final content = showRail
            ? preview
            : Stack(
                children: [
                  Positioned.fill(child: preview),
                  Positioned(
                    top: atBottom ? null : 0,
                    bottom: atBottom ? 0 : null,
                    left: 0,
                    right: 0,
                    child: DiscoveryQueueControlBar(
                      l10n: l10n,
                      isDesktop: isDesktop,
                      atBottom: atBottom,
                      currentIndex: _controller.currentIndex,
                      totalCount: _controller.totalCount,
                      progress: _controller.progress,
                      selectedState: _selectedState,
                      states: _libraryStates,
                      busy: _controller.isActionInProgress,
                      onAdd: () => _addWithState(_selectedState),
                      onStateSelected: (state) =>
                          setState(() => _selectedState = state),
                      onSkip: _controller.skip,
                      onNotInterested: _controller.markNotInterested,
                    ),
                  ),
                ],
              );

        if (!isDesktop) return content;

        return Column(
          children: [
            DesktopPageHeader(
              title: l10n.translate('discovery_queue'),
              leading: DesktopIconButton(
                icon: Icons.arrow_back_rounded,
                tooltip: l10n.translate('back'),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
            Expanded(child: content),
          ],
        );
      },
    );
  }
}
