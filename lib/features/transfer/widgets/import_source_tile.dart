import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/motion/app_motion.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/features/transfer/models/import_source.dart';
import 'package:mangabaka_app/features/transfer/widgets/transfer_labels.dart';

class ImportSourceTile extends StatelessWidget {
  final ImportSource source;
  final bool selected;
  final VoidCallback? onTap;

  const ImportSourceTile({
    super.key,
    required this.source,
    required this.selected,
    required this.onTap,
  });

  static const double logoSize = 52;

  static String nameOf(ImportSource source) =>
      source.siteName ?? TransferLabels.tr('import_open_file');

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(16);
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: AppMotion.base,
                curve: AppMotion.enter,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: selected ? c.accent : c.accent.withValues(alpha: 0),
                    width: 2,
                    strokeAlign: BorderSide.strokeAlignOutside,
                  ),
                ),
                child: AnimatedScale(
                  scale: selected ? 0.94 : 1,
                  duration: AppMotion.base,
                  curve: AppMotion.overshoot,
                  child: SizedBox.square(
                    dimension: logoSize,
                    child: ImportSourceLogo(source: source),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                nameOf(source),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppTypography.sans(
                  color: selected ? c.accent : c.text,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ImportSourceLogo extends StatelessWidget {
  final ImportSource source;

  const ImportSourceLogo({super.key, required this.source});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final logo = source.logo;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: ColoredBox(
        color: c.surfaceRaised,
        child: logo == null
            ? Icon(Icons.folder_open_rounded, color: c.accent, size: 24)
            : Image.asset(
                logo,
                fit: BoxFit.cover,
                cacheWidth: 160,
                filterQuality: FilterQuality.medium,
              ),
      ),
    );
  }
}
