part of 'transfer_screen.dart';

/// What the buttons of the screen do.
mixin _TransferActions on State<TransferScreen> {
  static final _logger = LoggingService.logger;

  TransferDeps get deps;
  ImportController get import;
  ExportController get export;
  BackupsController get backups;

  ImportSource? _source;
  bool isSaving = false;

  String? get siteName => _source?.siteName;

  /// Names the import side wherever it stands beside the library, which is on MangaBaka itself.
  String get sourceName => _source == ImportSource.mangaBaka
      ? TransferLabels.tr('import_tab')
      : siteName ?? TransferLabels.tr('import_tab');

  void startedFrom(ImportSource? source) => _source = source;

  Future<void> back() async {
    if (import.isBusy || backups.isUndoing) return;
    if (import.phase == ImportPhase.review) {
      final ok = await confirmListAction(
        context,
        icon: Icons.close_rounded,
        title: TransferLabels.tr('transfer_leave_title'),
        body: TransferLabels.tr('transfer_leave_body'),
        confirmLabel: TransferLabels.tr('transfer_leave'),
      );
      if (!ok || !mounted || import.phase != ImportPhase.review) return;
    }
    import.back();
  }

  Future<void> pickFile(ImportSource source) => _openFrom(
    source,
    () => widget.files.pick(source.fileTypes, several: source.hasSeveralFiles),
  );

  /// Matching what was opened can take minutes and be left halfway, so it is not guarded.
  Future<void> _openFrom(
    ImportSource source,
    Future<List<(String, Uint8List)>> Function() read,
  ) async {
    var files = const <(String, Uint8List)>[];
    await _guarded(() async => files = await read(), 'import_file_failed');
    if (files.isEmpty || !mounted) return;
    _source = source;
    await import.openFiles(files);
  }

  void openRow(ImportRow row) => showImportRow(
    context,
    review: import.review!,
    row: row,
    sourceName: sourceName,
    search: deps.search,
  );

  void resolve() => ResolveConflictsScreen.open(
    context,
    review: import.review!,
    sourceName: sourceName,
  );

  Future<void> startImport() async {
    // The review still takes a key press while it fades out.
    if (import.phase != ImportPhase.review) return;
    final open = import.review!.unresolved;
    if (open > 0) {
      final ok = await confirmListAction(
        context,
        icon: Icons.compare_arrows_rounded,
        title: TransferLabels.count('transfer_open_conflicts_title', open),
        body: TransferLabels.tr('transfer_open_conflicts_body'),
        confirmLabel: TransferLabels.tr('import_tab'),
        isDestructive: false,
      );
      if (!ok || !mounted) return;
    }
    await import.import();
    if (mounted) await backups.load();
  }

  Future<void> undo(
    String backupId, {
    BackupReason reason = BackupReason.beforeImport,
  }) async {
    final isReview = reason == BackupReason.beforeReview;
    final ok = await confirmListAction(
      context,
      icon: Icons.undo_rounded,
      title: TransferLabels.tr(
        isReview ? 'review_undo_title' : 'transfer_undo_title',
      ),
      body: TransferLabels.tr(
        isReview ? 'review_undo_body' : 'transfer_undo_body',
      ),
      confirmLabel: TransferLabels.tr('transfer_undo'),
    );
    if (!ok || !mounted) return;
    final outcome = await backups.undo(backupId);
    if (!mounted) return;
    if (outcome == null) {
      _say(TransferLabels.tr(backups.errorKey!), isError: true);
      return;
    }
    final done = TransferLabels.tr(
      isReview ? 'review_undone' : 'transfer_undone',
    );
    final rest = _undoDetail(outcome);
    final didNothing = outcome.restored + outcome.removed == 0;
    _say(
      didNothing ? rest ?? done : done,
      detail: didNothing ? null : rest,
      isError: outcome.failed > 0,
    );
    if (import.phase == ImportPhase.done) import.back();
  }

  static String? _undoDetail(UndoOutcome outcome) {
    final parts = [
      if (outcome.failed > 0)
        TransferLabels.count('transfer_n_failed', outcome.failed),
      if (outcome.kept > 0)
        TransferLabels.count('transfer_n_kept', outcome.kept),
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  Future<void> onBackup(BackupInfo backup, BackupAction action) =>
      switch (action) {
        BackupAction.undo => undo(backup.id, reason: backup.reason),
        BackupAction.restore => _openFrom(
          ImportSource.mangaBaka,
          () async => [await backups.read(backup)],
        ),
        BackupAction.save => _guarded(() async {
          final (name, bytes) = await backups.read(backup);
          await _save(name, bytes, 'application/json');
        }, 'transfer_save_failed'),
      };

  Future<void> saveExport({required bool share}) => _guarded(() async {
    final result = export.result!;
    final bytes = utf8.encode(result.text);
    final format = export.format;
    if (share) {
      await widget.files.share(export.fileName, bytes, format.mimeType);
    } else {
      await _save(export.fileName, bytes, format.mimeType);
    }
  }, 'export_failed');

  Future<void> saveReport() => _guarded(
    () => _save(
      'mangabaka-import-report.csv',
      utf8.encode(ImportReport.csv(import.review!, import.outcome!)),
      ExportFormat.csv.mimeType,
    ),
    'transfer_save_failed',
  );

  Future<void> saveMihon() => _guarded(
    () => _save(
      'mihon-with-mangabaka.tachibk',
      import.review!.track(import.file!.mihon!),
      'application/octet-stream',
    ),
    'transfer_save_failed',
  );

  Future<void> _save(String name, Uint8List bytes, String mimeType) async {
    if (await widget.files.save(name, bytes, mimeType)) {
      _say(TransferLabels.tr('transfer_saved', {'name': name}));
    }
  }

  Future<void> _guarded(Future<void> Function() action, String errorKey) async {
    if (isSaving) return;
    setState(() => isSaving = true);
    try {
      await action();
    } catch (e, st) {
      _logger.warning('A file could not be read or written', e, st);
      _say(TransferLabels.tr(errorKey), isError: true);
    } finally {
      if (mounted) setState(() => isSaving = false);
    }
  }

  void _say(String text, {String? detail, bool isError = false}) {
    if (!mounted) return;
    AppSnackBar.show(context, text, detail: detail, isError: isError);
  }
}
