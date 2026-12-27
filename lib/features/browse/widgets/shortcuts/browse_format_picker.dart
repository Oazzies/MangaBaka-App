import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/widgets/design/mb_pill.dart';
import 'package:mangabaka_app/features/browse/models/browse_chart.dart';

class BrowseFormatPicker extends StatefulWidget {
  final BrowseFormat selected;
  final ValueChanged<BrowseFormat> onSelected;

  const BrowseFormatPicker({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  @override
  State<BrowseFormatPicker> createState() => _BrowseFormatPickerState();
}

class _BrowseFormatPickerState extends State<BrowseFormatPicker> {
  final Map<BrowseFormat, GlobalKey> _keys = {
    for (final format in BrowseFormat.values) format: GlobalKey(),
  };

  @override
  void initState() {
    super.initState();
    _reveal(Duration.zero);
  }

  @override
  void didUpdateWidget(BrowseFormatPicker old) {
    super.didUpdateWidget(old);
    if (old.selected != widget.selected) _reveal(AppMotion.base);
  }

  void _reveal(
    Duration duration,
  ) => WidgetsBinding.instance.addPostFrameCallback((_) {
    final pill = _keys[widget.selected]!.currentContext;
    if (!mounted || pill == null) return;
    // Only this strip: the page around it scrolls too, and has to stay where it is.
    Scrollable.maybeOf(pill)?.position.ensureVisible(
      pill.findRenderObject()!,
      alignment: 0.5,
      duration: duration,
      curve: AppMotion.enter,
    );
  });

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    return MbPillStrip(
      padding: EdgeInsets.zero,
      pills: [
        for (final format in BrowseFormat.values)
          Semantics(
            key: _keys[format],
            button: true,
            selected: format == widget.selected,
            child: MbPill(
              label: l10n.translate(format.labelKey),
              selected: format == widget.selected,
              onTap: () => widget.onSelected(format),
            ),
          ),
      ],
    );
  }
}
