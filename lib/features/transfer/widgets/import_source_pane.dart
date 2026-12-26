import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/widgets/derived_layout_builder.dart';
import 'package:mangabaka_app/core/widgets/mb_reveal.dart';
import 'package:mangabaka_app/features/transfer/controllers/backups_controller.dart';
import 'package:mangabaka_app/features/transfer/controllers/import_controller.dart';
import 'package:mangabaka_app/features/transfer/models/import_record.dart';
import 'package:mangabaka_app/features/transfer/models/import_source.dart';
import 'package:mangabaka_app/features/transfer/widgets/backups_section.dart';
import 'package:mangabaka_app/features/transfer/widgets/import_source_step.dart';
import 'package:mangabaka_app/features/transfer/widgets/import_source_tile.dart';
import 'package:mangabaka_app/features/transfer/widgets/paste_surface.dart';
import 'package:mangabaka_app/features/transfer/widgets/transfer_labels.dart';
import 'package:mangabaka_app/features/transfer/widgets/transfer_notice.dart';

/// Where the list comes from: a site, a file, or whatever is typed.
class ImportSourcePane extends StatefulWidget {
  final ImportController controller;
  final BackupsController backups;
  final TextEditingController text;
  final ValueChanged<ImportSource> onPickFile;
  final ValueChanged<String> onOpenPage;
  final void Function(BackupInfo backup, BackupAction action) onBackup;

  /// Where the list that is about to be read comes from; null for typed titles.
  final ValueChanged<ImportSource?> onStart;

  const ImportSourcePane({
    super.key,
    required this.controller,
    required this.backups,
    required this.text,
    required this.onPickFile,
    required this.onOpenPage,
    required this.onBackup,
    required this.onStart,
  });

  @override
  State<ImportSourcePane> createState() => _ImportSourcePaneState();
}

class _ImportSourcePaneState extends State<ImportSourcePane> {
  static const double _besideFrom = 760;
  static const int _columns = 4;

  ImportSource? _selected;

  ImportController get _import => widget.controller;

  void _tap(ImportSource source) {
    if (_import.isReading) return;
    if (!source.needsStep) {
      setState(() => _selected = null);
      widget.onPickFile(source);
      return;
    }
    setState(() => _selected = _selected == source ? null : source);
  }

  @override
  Widget build(BuildContext context) {
    final bottom =
        MediaQuery.paddingOf(context).bottom +
        MediaQuery.viewInsetsOf(context).bottom;
    return DerivedLayoutBuilder<bool>(
      derive: (constraints) => constraints.maxWidth >= _besideFrom,
      builder: (context, beside) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16, 12, 16, 24 + bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TransferNotice(
              text: switch (_import.errorKey) {
                null => null,
                final key => TransferLabels.tr(key),
              },
              padding: const EdgeInsets.only(bottom: 12),
            ),
            if (beside)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _sites()),
                  const SizedBox(width: 24),
                  Expanded(child: _paste()),
                ],
              )
            else ...[
              _sites(),
              const SizedBox(height: 16),
              _paste(),
            ],
            BackupsSection(
              controller: widget.backups,
              onAction: widget.onBackup,
            ),
          ],
        ),
      ),
    );
  }

  Widget _paste() => MbEntrance(
    index: ImportSource.values.length,
    child: PasteSurface(
      controller: widget.text,
      busy: _import.isReading,
      onContinue: (text, format) {
        widget.onStart(null);
        _import.openText(text, as: format);
      },
    ),
  );

  Widget _sites() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < ImportSource.values.length; i += _columns)
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final source in ImportSource.values.skip(i).take(_columns))
              Expanded(
                child: _PopIn(
                  index: source.index,
                  child: ImportSourceTile(
                    key: ValueKey('source_${source.name}'),
                    source: source,
                    selected: _selected == source,
                    onTap: () => _tap(source),
                  ),
                ),
              ),
          ],
        ),
      MbReveal(
        child: switch (_selected) {
          null => null,
          final source => Padding(
            padding: const EdgeInsets.only(top: 12),
            child: ImportSourceStep(
              key: ValueKey('step_${source.name}'),
              source: source,
              busy: _import.isReading,
              onUser: (user) {
                widget.onStart(source);
                _import.openProfile(source.profile!, user);
              },
              onPickFile: () => widget.onPickFile(source),
              onOpenPage: () => widget.onOpenPage(source.exportPage!),
            ),
          ),
        },
      ),
    ],
  );
}

/// The logos land one after the other, slightly past their size and back.
class _PopIn extends StatefulWidget {
  final int index;
  final Widget child;

  const _PopIn({required this.index, required this.child});

  @override
  State<_PopIn> createState() => _PopInState();
}

class _PopInState extends State<_PopIn> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    final delay = AppMotion.staggerDelay(widget.index);
    final total = delay + AppMotion.slow;
    _controller = AnimationController(vsync: this, duration: total)..forward();
    _scale = CurvedAnimation(
      parent: _controller,
      curve: Interval(
        delay.inMicroseconds / total.inMicroseconds,
        1,
        curve: AppMotion.overshoot,
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ScaleTransition(scale: _scale, child: widget.child);
}
