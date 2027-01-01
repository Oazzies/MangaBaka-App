import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/network/paged_list.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/features/stacks/models/stack_summary.dart';
import 'package:mangabaka_app/features/stacks/services/stack_exceptions.dart';

/// Hands on the last stacks that loaded, so a reload that fails doesn't take them away.
class KeptStacksBuilder extends StatefulWidget {
  final Future<PagedList<StackSummary>> future;
  final Widget Function(
    BuildContext context,
    List<StackSummary> stacks,
    AsyncSnapshot<PagedList<StackSummary>> load,
  )
  builder;

  const KeptStacksBuilder({
    super.key,
    required this.future,
    required this.builder,
  });

  @override
  State<KeptStacksBuilder> createState() => _KeptStacksBuilderState();
}

class _KeptStacksBuilderState extends State<KeptStacksBuilder> {
  List<StackSummary> _stacks = const [];

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: widget.future,
    builder: (context, load) {
      _stacks = load.data?.items ?? _stacks;
      return widget.builder(context, _stacks, load);
    },
  );
}

class StacksLoadError extends StatelessWidget {
  final Object error;
  final VoidCallback onRetry;

  const StacksLoadError({
    super.key,
    required this.error,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Text(
            stackErrorMessage(error, l10n),
            textAlign: TextAlign.center,
            style: AppTypography.sans(
              color: context.colors.textMuted,
              fontSize: 14,
            ),
          ),
          TextButton(onPressed: onRetry, child: Text(l10n.translate('retry'))),
        ],
      ),
    );
  }
}

class StacksEmpty extends StatelessWidget {
  final String textKey;

  const StacksEmpty({super.key, required this.textKey});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 64),
    child: Column(
      children: [
        Icon(Icons.layers_rounded, size: 44, color: context.colors.textMuted),
        const SizedBox(height: 12),
        Text(
          LocalizationService().translate(textKey),
          textAlign: TextAlign.center,
          style: AppTypography.sans(
            color: context.colors.textMuted,
            fontSize: 14,
          ),
        ),
      ],
    ),
  );
}
