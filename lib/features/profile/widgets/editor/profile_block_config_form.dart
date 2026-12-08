import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/adaptive_form.dart';
import 'package:mangabaka_app/core/widgets/design/mb_button.dart';
import 'package:mangabaka_app/features/profile/models/block_config_schema.dart';
import 'package:mangabaka_app/features/profile/models/my_profile_blocks.dart';
import 'package:mangabaka_app/features/profile/widgets/editor/block_type_sheet.dart';
import 'package:mangabaka_app/features/profile/widgets/editor/config_field_input.dart';

/// The block's settings, as its catalog schema describes them; null when cancelled.
Future<Map<String, dynamic>?> showProfileBlockConfigForm(
  BuildContext context, {
  required ProfileBlockType type,
  required Map<String, dynamic> config,
  Future<List<(int, String)>> Function()? myStacks,
}) => showAdaptiveForm<Map<String, dynamic>>(
  context: context,
  title: blockTypeLabel(type.key),
  tall: BlockConfigSchema.fromJson(
    type.configSchema,
  ).fields.any((f) => f.kind == ConfigFieldKind.markdown),
  builder: (_) =>
      ProfileBlockConfigForm(type: type, config: config, myStacks: myStacks),
);

class ProfileBlockConfigForm extends StatefulWidget {
  final ProfileBlockType type;
  final Map<String, dynamic> config;
  final Future<List<(int, String)>> Function()? myStacks;

  const ProfileBlockConfigForm({
    super.key,
    required this.type,
    required this.config,
    this.myStacks,
  });

  @override
  State<ProfileBlockConfigForm> createState() => _ProfileBlockConfigFormState();
}

class _ProfileBlockConfigFormState extends State<ProfileBlockConfigForm> {
  late final BlockConfigSchema _schema = BlockConfigSchema.fromJson(
    widget.type.configSchema,
  );
  late Map<String, dynamic> _config = Map.of(widget.config);
  List<(int, String)>? _stacks;

  @override
  void initState() {
    super.initState();
    final load = widget.myStacks;
    if (load != null && _schema.fields.any((f) => f.name == 'stack_id')) {
      load()
          .then((stacks) {
            if (mounted) setState(() => _stacks = stacks);
          })
          .catchError((Object e) {
            LoggingService.logger.warning('Listing your stacks failed: $e');
          });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    final c = context.colors;
    final isPage = AdaptiveFormPage.isPage(context);
    final problems = _schema.problems(_config);
    final fields = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final f in _schema.fields)
          if (f.editable || _config.containsKey(f.name))
            ConfigFieldInput(
              key: ValueKey(f.name),
              field: f,
              value: _config[f.name],
              problem: problems[f.name],
              idChoices: f.name == 'stack_id' ? _stacks : null,
              onChanged: (v) => setState(
                () => _config = BlockConfigSchema.withValue(_config, f, v),
              ),
            ),
      ],
    );
    final actions = Row(
      children: [
        Expanded(
          child: MbSecondaryButton(
            label: l10n.translate('cancel'),
            expand: true,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: MbPrimaryButton(
            label: l10n.translate('save'),
            expand: true,
            onPressed: problems.isEmpty
                ? () => Navigator.of(context).pop(_config)
                : null,
          ),
        ),
      ],
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        isPage ? 8 : 20,
        24,
        20 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!isPage)
            Text(
              blockTypeLabel(widget.type.key).toUpperCase(),
              style: AppTypography.display(color: c.text, fontSize: 18),
            ),
          if (isPage)
            fields
          else
            Flexible(child: SingleChildScrollView(child: fields)),
          const SizedBox(height: 20),
          actions,
        ],
      ),
    );
  }
}
