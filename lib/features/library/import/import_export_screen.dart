import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/widgets/app_snack_bar.dart';
import 'package:mangabaka_app/desktop/screens/library/desktop_import_export_view.dart';
import 'package:mangabaka_app/features/library/export/export_service.dart';
import 'package:mangabaka_app/features/library/import/bulk_import_controller.dart';
import 'package:mangabaka_app/features/library/import/import_export_actions.dart';
import 'package:mangabaka_app/features/library/import/import_export_body.dart';
import 'package:mangabaka_app/features/library/import/import_export_dialogs.dart';
import 'package:mangabaka_app/features/library/import/import_parser.dart';
import 'package:mangabaka_app/features/library/import/import_sources.dart';
import 'package:mangabaka_app/features/library/models/library_entry.dart';
import 'package:mangabaka_app/features/library/services/library_service.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/shared/transitions/app_transitions.dart';

class ImportExportScreen extends StatefulWidget {
  const ImportExportScreen({super.key});

  static void open(BuildContext context) => Navigator.of(
    context,
  ).push(AppTransitions.slideRight(const ImportExportScreen()));

  @override
  State<ImportExportScreen> createState() => _ImportExportScreenState();
}

class _ImportExportScreenState extends State<ImportExportScreen> {
  late final SeriesMatchService _matcher = SeriesMatchService();
  late final LibraryService _library = getIt<LibraryService>();
  late final BulkImportController _controller;
  final TextEditingController _text = TextEditingController();

  ImportExportTab _tab = ImportExportTab.import;

  ImportFormat _format = ImportFormat.auto;
  bool _useStates = true;

  String? _sourceLabel;

  ExportFormat _exportFormat = ExportFormat.mangaBaka;
  final Set<String> _exportStates = {...DesktopImportExportView.states};
  bool _exporting = false;

  static const List<String> _fileExtensions = [
    'txt',
    'csv',
    'json',
    'xml',
    'gz',
    'tachibk',
    'proto',
  ];

  @override
  void initState() {
    super.initState();
    _controller = BulkImportController(
      match: _matcher.match,
      isInLibrary: (id) async =>
          await _library.database.libraryEntriesDao.getEntryBySeriesId(id) !=
          null,
      addBatch: _library.createLibraryEntriesBatch,
      syncStatus: _library.syncStatus,
      state: SettingsManager().addLibraryDefaultTab,
    );
    _text.addListener(_onTextChanged);
  }

  void _onTextChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _text.removeListener(_onTextChanged);
    _controller.dispose();
    _matcher.dispose();
    _text.dispose();
    super.dispose();
  }

  void _match() => _controller.start(
    _text.text,
    format: _format,
    useStates: _useStates,
    fileName: _sourceLabel,
  );

  List<ImportSource> _sources(LocalizationService l10n) => buildImportSources(
    onAniList: _fromAniList,
    onKitsu: _fromKitsu,
    onOpenFileAs: _openFileAs,
    onPaste: _paste,
    onOpenFile: _openFile,
  );

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final pasted = data?.text;
    if (pasted == null || pasted.trim().isEmpty || !mounted) return;
    setState(() => _sourceLabel = null);
    _text.text = pasted;
  }

  Future<void> _openFile() => _pickFile(allowedExtensions: _fileExtensions);

  Future<void> _openFileAs({
    required List<String> extensions,
    required String labelKey,
  }) => _pickFile(allowedExtensions: extensions, labelPrefixKey: labelKey);

  Future<void> _pickFile({
    required List<String> allowedExtensions,
    String? labelPrefixKey,
  }) async {
    try {
      final result = await pickAndReadImportFile(
        allowedExtensions: allowedExtensions,
        labelPrefixKey: labelPrefixKey,
      );
      if (result == null || !mounted) return;
      _applySourceText(result.label, result.contents);
    } on ImportSourceException catch (e) {
      _sourceFailed(e);
    } catch (e, st) {
      LoggingService.logger.warning('Failed to open import file', e, st);
      _sourceFailed(const ImportSourceException('import_file_failed'));
    }
  }

  void _applySourceText(String label, String contents) {
    setState(() {
      _sourceLabel = label;
      _format = ImportFormat.auto;
    });
    _text.text = contents;
  }

  void _sourceFailed(ImportSourceException e) {
    if (!mounted) return;
    AppSnackBar.show(
      context,
      LocalizationService().translate(e.key),
      isError: true,
    );
  }

  Future<void> _fromAniList() =>
      _runTrackerFetch(() => fetchAniListImportList(context));

  Future<void> _fromKitsu() =>
      _runTrackerFetch(() => fetchKitsuImportList(context));

  Future<void> _runTrackerFetch(
    Future<({String label, String contents})?> Function() fetch,
  ) async {
    try {
      final result = await fetch();
      if (result == null || !mounted) return;
      _applySourceText(result.label, result.contents);
    } on ImportSourceException catch (e) {
      _sourceFailed(e);
    }
  }

  void _clearText() {
    setState(() => _sourceLabel = null);
    _text.clear();
  }

  void _back() {
    if (_controller.hasRows) {
      _controller.reset();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  Future<void> _add() async {
    final l10n = LocalizationService();
    try {
      final result = await _controller.addSelected();
      if (!mounted || result.isEmpty) return;
      AppSnackBar.show(
        context,
        importAddedMessage(l10n, result),
        isError: result.failed.isNotEmpty,
      );
      // Rows that failed stay selected for another try.
      if (result.failed.isEmpty) Navigator.of(context).pop();
    } catch (e, st) {
      LoggingService.logger.warning('Failed to add imported entries', e, st);
      if (!mounted) return;
      AppSnackBar.show(context, l10n.translate('failed_to_add'), isError: true);
    }
  }

  void _toggleExportState(String state) {
    setState(() {
      if (_exportStates.contains(state)) {
        if (_exportStates.length > 1) _exportStates.remove(state);
      } else {
        _exportStates.add(state);
      }
    });
  }

  Future<void> _doExport(List<LibraryEntry> entries) async {
    final l10n = LocalizationService();
    final filtered = entries
        .where((e) => _exportStates.contains(e.state))
        .toList();
    if (filtered.isEmpty || _exporting) return;

    setState(() => _exporting = true);
    try {
      final count = await exportLibraryToShareSheet(
        filteredEntries: filtered,
        format: _exportFormat,
      );
      if (!mounted) return;
      AppSnackBar.show(
        context,
        l10n.translate('export_done').replaceAll('{count}', '$count'),
      );
    } catch (e, st) {
      LoggingService.logger.warning('Failed to export library', e, st);
      if (!mounted) return;
      AppSnackBar.show(context, l10n.translate('export_failed'), isError: true);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = LocalizationService();
    return ImportExportScaffold(
      tab: _tab,
      onTabChanged: (t) => setState(() => _tab = t),
      controller: _controller,
      library: _library,
      isLoggedIn: getIt<ProfileAuthService>().isLoggedIn,
      textController: _text,
      sources: _sources(l10n),
      format: _format,
      onFormatChanged: (f) => setState(() => _format = f),
      useStates: _useStates,
      onUseStatesChanged: (v) => setState(() => _useStates = v),
      sourceLabel: _sourceLabel,
      onBack: _back,
      onClear: _clearText,
      onMatch: _match,
      onAdd: _add,
      exportStates: _exportStates,
      onToggleExportState: _toggleExportState,
      exportFormat: _exportFormat,
      onExportFormatChanged: (f) => setState(() => _exportFormat = f),
      isExporting: _exporting,
      onExport: _doExport,
    );
  }
}
