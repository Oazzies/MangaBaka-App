import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/adaptive_form.dart';
import 'package:mangabaka_app/core/widgets/app_snack_bar.dart';
import 'package:mangabaka_app/features/profile/controllers/profile_editor_controller.dart';
import 'package:mangabaka_app/features/profile/models/banner_upload.dart';
import 'package:mangabaka_app/features/profile/models/my_profile_blocks.dart';
import 'package:mangabaka_app/features/profile/widgets/editor/banner_image_picker.dart';
import 'package:mangabaka_app/features/profile/widgets/editor/block_type_sheet.dart';
import 'package:mangabaka_app/features/profile/widgets/editor/profile_block_config_form.dart';
import 'package:mangabaka_app/features/series/services/series_search_service.dart';
import 'package:mangabaka_app/features/series/services/series_service.dart';
import 'package:mangabaka_app/features/stacks/widgets/stack_series_picker.dart';

/// A file the user picked: its name and size before anything is read.
typedef PickedBannerFile = ({
  String name,
  int? length,
  Future<Uint8List> Function() read,
});

typedef BannerFilePicker = Future<PickedBannerFile?> Function();

Future<PickedBannerFile?> pickBannerFile() async {
  final file = await FilePicker.pickFile(
    type: FileType.custom,
    allowedExtensions: BannerUpload.extensions,
    dialogTitle: LocalizationService().translate('profile_edit_banner_upload'),
  );
  if (file == null) return null;
  return (name: file.name, length: await file.length(), read: file.readAsBytes);
}

/// What the editor's sections ask for that needs a dialog, a picker or a route.
class ProfileEditorActions {
  final ProfileEditorController controller;
  final SeriesSearchService search;
  final SeriesService series;
  final BannerFilePicker pickFile;

  /// Your stacks for a stack block, or null to type an id (no stack scope yet).
  final Future<List<(int, String)>> Function()? myStacks;

  const ProfileEditorActions({
    required this.controller,
    required this.search,
    required this.series,
    this.pickFile = pickBannerFile,
    this.myStacks,
  });

  LocalizationService get _l10n => LocalizationService();

  /// Size and type are checked before the file is read, and long before it is sent.
  Future<void> upload(BuildContext context) async {
    final file = await pickFile();
    if (file == null || !context.mounted) return;
    if (_refused(context, BannerUpload.check(file.name, file.length))) return;
    try {
      final bytes = await file.read();
      if (!context.mounted) return;
      if (_refused(context, BannerUpload.check(file.name, bytes.length))) {
        return;
      }
      controller.stageUpload(BannerUpload(name: file.name, bytes: bytes));
    } catch (e, st) {
      LoggingService.logger.warning('Reading the banner file failed', e, st);
      if (context.mounted) _error(context, 'profile_edit_banner_unreadable');
    }
  }

  Future<void> pickImage(BuildContext context) async {
    final image = await showBannerImagePicker(
      context,
      search: search,
      series: series,
    );
    if (image != null) controller.stagePick(image);
  }

  Future<void> remove(BuildContext context) async {
    final l10n = _l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: context.colors.surface,
        title: Text(l10n.translate('profile_edit_remove_banner_title')),
        content: Text(l10n.translate('profile_edit_remove_banner_body')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.translate('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              l10n.translate('profile_edit_banner_remove'),
              style: TextStyle(color: context.colors.error),
            ),
          ),
        ],
      ),
    );
    if (ok == true) controller.stageRemove();
  }

  Future<void> pickBannerSeries(BuildContext context) => showAdaptiveForm<void>(
    context: context,
    title: _l10n.translate('profile_edit_pick_series'),
    scrollable: false,
    builder: (context) => AdaptiveFormFrame(
      title: _l10n.translate('profile_edit_pick_series'),
      closeLabel: _l10n.translate('cancel'),
      child: StackSeriesSearch(
        searchService: search,
        isAdded: (id) => '${controller.bannerSeries.id}' == id,
        autofocus: true,
        onToggle: (s) {
          controller.setBannerSeries(int.tryParse(s.id), s.title);
          Navigator.of(context).pop();
        },
      ),
    ),
  );

  Future<void> addBlock(BuildContext context, {int? split, int? column}) async {
    final inColumn = split != null && column != null;
    if (inColumn && !_columnsEditable(split)) return;
    final type = await showBlockTypeSheet(context, [
      for (final t in controller.catalog)
        if (!inColumn || t.key != 'split') t,
    ]);
    if (type == null) return;
    if (inColumn) {
      controller.editLayout((d) => d.setColumn(split, column, type));
    } else if (!controller.layout.full) {
      controller.editLayout((d) => d.add(type));
    }
  }

  Future<void> editBlock(BuildContext context, int index, {int? column}) async {
    final top = controller.layout.items[index];
    if (column != null && !_columnsEditable(index)) return;
    final item = column == null ? top : top.columns[column];
    final ProfileBlockType? type = item?.typeIn(controller.catalog);
    if (item == null || type == null) return;
    final config = await showProfileBlockConfigForm(
      context,
      type: type,
      config: item.config,
      myStacks: myStacks,
    );
    if (config == null) return;
    controller.editLayout((d) => d.setConfig(index, config, column: column));
  }

  bool _columnsEditable(int index) =>
      controller.layout.items[index].columnsEditableIn(controller.catalog);

  bool _refused(BuildContext context, BannerUploadProblem? problem) {
    if (problem == null) return false;
    _error(context, switch (problem) {
      BannerUploadProblem.tooLarge => 'profile_edit_banner_too_large',
      BannerUploadProblem.unsupportedType => 'profile_edit_banner_unsupported',
      BannerUploadProblem.unknownSize => 'profile_edit_banner_unreadable',
    });
    return true;
  }

  void _error(BuildContext context, String key) =>
      AppSnackBar.show(context, _l10n.translate(key), isError: true);
}
