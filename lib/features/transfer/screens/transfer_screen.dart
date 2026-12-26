import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/navigation/external_links.dart';
import 'package:mangabaka_app/core/widgets/app_snack_bar.dart';
import 'package:mangabaka_app/core/widgets/mb_drawer.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/features/lists/widgets/library_list_dialogs.dart';
import 'package:mangabaka_app/features/lists/widgets/sign_in_prompt.dart';
import 'package:mangabaka_app/features/transfer/controllers/backups_controller.dart';
import 'package:mangabaka_app/features/transfer/controllers/export_controller.dart';
import 'package:mangabaka_app/features/transfer/controllers/import_controller.dart';
import 'package:mangabaka_app/features/transfer/controllers/import_report.dart';
import 'package:mangabaka_app/features/transfer/models/import_plan.dart';
import 'package:mangabaka_app/features/transfer/models/import_record.dart';
import 'package:mangabaka_app/features/transfer/models/import_row.dart';
import 'package:mangabaka_app/features/transfer/models/import_source.dart';
import 'package:mangabaka_app/features/transfer/models/library_export.dart';
import 'package:mangabaka_app/features/transfer/screens/resolve_conflicts_screen.dart';
import 'package:mangabaka_app/features/transfer/screens/transfer_deps.dart';
import 'package:mangabaka_app/features/transfer/screens/transfer_files.dart';
import 'package:mangabaka_app/features/transfer/screens/transfer_frame.dart';
import 'package:mangabaka_app/features/transfer/widgets/backups_section.dart';
import 'package:mangabaka_app/features/transfer/widgets/export_pane.dart';
import 'package:mangabaka_app/features/transfer/widgets/import_columns_pane.dart';
import 'package:mangabaka_app/features/transfer/widgets/import_done_pane.dart';
import 'package:mangabaka_app/features/transfer/widgets/import_matching_pane.dart';
import 'package:mangabaka_app/features/transfer/widgets/import_progress_pane.dart';
import 'package:mangabaka_app/features/transfer/widgets/import_review_pane.dart';
import 'package:mangabaka_app/features/transfer/widgets/import_row_sheet.dart';
import 'package:mangabaka_app/features/transfer/widgets/import_source_pane.dart';
import 'package:mangabaka_app/features/transfer/widgets/transfer_labels.dart';
import 'package:mangabaka_app/shared/transitions/app_transitions.dart';

part 'transfer_actions_part.dart';

/// Import and export: a drawer on phones and tablets, a page on desktop.
class TransferScreen extends StatefulWidget {
  final TransferDeps Function() deps;
  final TransferFiles files;

  const TransferScreen({
    super.key,
    this.deps = TransferDeps.fromLocator,
    this.files = const TransferFiles(),
  });

  static Future<void> open(BuildContext context) =>
      DesktopLayout.isActive(context)
      ? Navigator.of(
          context,
        ).push(AppTransitions.slideRight(const TransferScreen()))
      : showMbDrawer<void>(
          context: context,
          builder: (_) => const TransferScreen(),
        );

  @override
  State<TransferScreen> createState() => _TransferScreenState();
}

class _TransferScreenState extends State<TransferScreen> with _TransferActions {
  @override
  late final TransferDeps deps = widget.deps();
  @override
  late final ImportController import = deps.importController();
  @override
  late final ExportController export = deps.exportController();
  @override
  late final BackupsController backups = deps.backupsController();
  final TextEditingController _text = TextEditingController();

  TransferTab _tab = TransferTab.import;

  @override
  void initState() {
    super.initState();
    if (deps.auth.isLoggedIn) backups.load();
  }

  @override
  void dispose() {
    import.dispose();
    export.dispose();
    backups.dispose();
    deps.dispose();
    _text.dispose();
    super.dispose();
  }

  void _setTab(TransferTab tab) {
    FocusScope.of(context).unfocus();
    setState(() => _tab = tab);
    if (tab == TransferTab.export && !export.isLoaded) export.load();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([deps.auth, import, backups]),
    builder: (context, _) {
      final signedIn = deps.auth.isLoggedIn;
      final phase = import.phase;
      final atStart = _tab == TransferTab.export || phase == ImportPhase.source;
      return PopScope(
        canPop: atStart || (phase == ImportPhase.done && !backups.isUndoing),
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) back();
        },
        child: TransferFrame(
          title: _title(phase, atStart),
          subtitle: atStart ? null : siteName,
          tab: signedIn && atStart ? _tab : null,
          onTab: _setTab,
          canLeave: !import.isBusy && !backups.isUndoing,
          onBack: atStart || phase == ImportPhase.done ? null : back,
          isCentered:
              !signedIn ||
              _tab == TransferTab.import &&
                  const {
                    ImportPhase.matching,
                    ImportPhase.importing,
                    ImportPhase.done,
                  }.contains(phase),
          paneKey: ValueKey(
            !signedIn
                ? 'signed_out'
                : _tab == TransferTab.export
                ? 'export'
                : phase,
          ),
          child: !signedIn
              ? SignInPrompt(
                  auth: deps.auth,
                  icon: Icons.import_export_rounded,
                  messageKey: 'login_prompt_transfer',
                )
              : _tab == TransferTab.export
              ? ExportPane(
                  controller: export,
                  isSaving: isSaving,
                  onSave: () => saveExport(share: false),
                  onShare: DesktopLayout.isDesktopPlatform
                      ? null
                      : () => saveExport(share: true),
                )
              : _import(phase),
        ),
      );
    },
  );

  static String _title(ImportPhase phase, bool atStart) => TransferLabels.tr(
    atStart
        ? 'import_export_title'
        : switch (phase) {
            ImportPhase.columns => 'transfer_title_columns',
            ImportPhase.review => 'transfer_title_review',
            ImportPhase.done => 'transfer_title_done',
            _ => 'import_tab',
          },
  );

  Widget _import(ImportPhase phase) => switch (phase) {
    ImportPhase.source => ImportSourcePane(
      controller: import,
      backups: backups,
      text: _text,
      onPickFile: pickFile,
      onOpenPage: ExternalLinks.openString,
      onBackup: onBackup,
      onStart: startedFrom,
    ),
    ImportPhase.columns => ImportColumnsPane(
      table: import.table!,
      entries: import.file!.entries.length,
      errorKey: import.errorKey,
      onChanged: import.setTable,
      onContinue: import.match,
    ),
    ImportPhase.matching => ImportMatchingPane(controller: import),
    ImportPhase.review => ImportReviewPane(
      controller: import,
      onOpenRow: openRow,
      onResolve: resolve,
      onImport: startImport,
    ),
    ImportPhase.importing => ImportProgressPane(controller: import),
    ImportPhase.done => ImportDonePane(
      outcome: import.outcome!,
      hasReport: ImportReport.leftOut(
        import.review!,
        import.outcome!,
      ).isNotEmpty,
      isUndoing: backups.isUndoing,
      onClose: () => Navigator.of(context).pop(),
      onUndo: () => undo(import.outcome!.backupId),
      onSaveReport: saveReport,
      onSaveMihon: import.file?.mihon == null ? null : saveMihon,
    ),
  };
}
