import 'package:flutter/material.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/navigation/unsaved_changes.dart';
import 'package:mangabaka_app/core/theme/app_typography.dart';
import 'package:mangabaka_app/core/theme/theme_context.dart';
import 'package:mangabaka_app/core/widgets/app_snack_bar.dart';
import 'package:mangabaka_app/core/widgets/design/mb_screen_header.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';
import 'package:mangabaka_app/desktop/desktop_layout.dart';
import 'package:mangabaka_app/desktop/screens/profile/desktop_profile_block_rails.dart';
import 'package:mangabaka_app/desktop/screens/profile/desktop_profile_editor_page.dart';
import 'package:mangabaka_app/features/profile/controllers/profile_editor_controller.dart';
import 'package:mangabaka_app/features/profile/models/profile_details.dart';
import 'package:mangabaka_app/features/profile/models/profile_edit_rules.dart';
import 'package:mangabaka_app/features/profile/services/my_stack_choices.dart';
import 'package:mangabaka_app/features/profile/services/profile_api.dart';
import 'package:mangabaka_app/features/profile/services/profile_auth_service.dart';
import 'package:mangabaka_app/features/profile/widgets/blocks/profile_block_rails.dart';
import 'package:mangabaka_app/features/profile/widgets/editor/block_type_sheet.dart';
import 'package:mangabaka_app/features/profile/widgets/editor/profile_edit_gate.dart';
import 'package:mangabaka_app/features/profile/widgets/editor/profile_editor_actions.dart';
import 'package:mangabaka_app/features/profile/widgets/editor/profile_editor_body.dart';
import 'package:mangabaka_app/features/profile/widgets/editor/profile_editor_dialogs.dart';
import 'package:mangabaka_app/features/profile/widgets/editor/profile_links_editor.dart';
import 'package:mangabaka_app/features/profile/widgets/login/scope_gate.dart';
import 'package:mangabaka_app/features/series/services/series_search_service.dart';
import 'package:mangabaka_app/features/series/services/series_service.dart';
import 'package:mangabaka_app/features/stacks/services/stack_service.dart';
import 'package:mangabaka_app/features/stacks/widgets/stack_auth_gate.dart';
import 'package:mangabaka_app/shared/transitions/app_transitions.dart';

/// Pops with the profile as saved once anything reached the server, otherwise null.
class ProfileEditorScreen extends StatefulWidget {
  final BannerFilePicker pickFile;

  const ProfileEditorScreen({super.key, this.pickFile = pickBannerFile});

  static Future<ProfileDetails?> open(BuildContext context) => Navigator.of(
    context,
  ).push<ProfileDetails>(AppTransitions.slideUp(const ProfileEditorScreen()));

  /// A session from before profile editing asks to sign in again here, and nowhere else.
  static Future<ProfileDetails?> openGated(
    BuildContext context,
    ProfileAuthService auth,
  ) async {
    if (!await ensureScopeAccess(context, auth, profileEditScopeGate)) {
      return null;
    }
    if (!context.mounted) return null;
    return open(context);
  }

  @override
  State<ProfileEditorScreen> createState() => _ProfileEditorScreenState();
}

class _ProfileEditorScreenState extends State<ProfileEditorScreen>
    with SingleTickerProviderStateMixin {
  final LocalizationService _l10n = LocalizationService();
  late final ProfileEditorController _c = ProfileEditorController(
    api: getIt<ProfileApi>(),
  );
  // Not lazy: a wide layout would first build it in dispose(), when vsync can no longer be read.
  late final TabController _tabs;
  late final ProfileEditorActions _actions = ProfileEditorActions(
    controller: _c,
    search: getIt<SeriesSearchService>(),
    series: getIt<SeriesService>(),
    pickFile: widget.pickFile,
    myStacks: stackAccess(getIt<ProfileAuthService>()) == ScopeAccess.ready
        ? () => myStackChoices(getIt<StackService>())
        : null,
  );
  bool _showErrors = false;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _c.load();
  }

  @override
  void dispose() {
    _c.dispose();
    _tabs.dispose();
    super.dispose();
  }

  String? _problemText() {
    if (_c.bioLength > ProfileEditRules.bioMax) {
      return _l10n
          .translate('profile_edit_bio_too_long')
          .replaceAll('{n}', '${ProfileEditRules.bioMax}');
    }
    if (_c.linkProblem case (_, final p)) return linkProblemText(p, _l10n);
    final layout = _c.layoutProblems.firstOrNull;
    if (layout == null) return null;
    final top = _c.layout.items[layout.index];
    final item = layout.column == null ? top : top.columns[layout.column!];
    return _l10n
        .translate('profile_edit_layout_problem')
        .replaceAll('{name}', blockTypeLabel(item?.key));
  }

  Future<void> _save() async {
    if (_c.saving || _c.loading) return;
    final problem = _problemText();
    if (problem != null) {
      setState(() => _showErrors = true);
      AppSnackBar.show(context, problem, isError: true);
      return;
    }
    if (!_c.dirty) {
      Navigator.of(context).pop(_c.written);
      return;
    }
    try {
      final saved = await _c.save();
      if (!mounted) return;
      AppSnackBar.show(context, _l10n.translate('profile_edit_saved'));
      Navigator.of(context).pop(saved);
    } catch (e) {
      if (!mounted) return;
      if (isNewerProfileBlocks(e)) {
        if (await askReloadProfileLayout(context)) await _reloadLayout();
        return;
      }
      AppSnackBar.show(
        context,
        profileEditErrorMessage(e, _l10n),
        isError: true,
      );
    }
  }

  Future<void> _reloadLayout() async {
    try {
      await _c.reloadLayout();
    } catch (e) {
      if (mounted) {
        AppSnackBar.show(
          context,
          profileEditErrorMessage(e, _l10n),
          isError: true,
        );
      }
    }
  }

  Future<bool>? _question;

  /// Back and a tab switch can both ask while the question is open, and share its answer.
  Future<bool> _confirmClose() async {
    if (_c.saving) return false;
    if (!_c.dirty) return true;
    return _question ??= confirmDiscardProfileEdits(
      context,
      partlySaved: _c.written != null,
    ).whenComplete(() => _question = null);
  }

  /// Whatever already reached the server goes back with the route, so the header shows it.
  Future<void> _close() async {
    if (await _confirmClose() && mounted) Navigator.of(context).pop(_c.written);
  }

  @override
  Widget build(BuildContext context) {
    final desktop = DesktopLayout.isActive(context);
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) {
        final body = UnsavedChanges(
          confirmClose: _c.saving || _c.dirty ? _confirmClose : null,
          child: IgnorePointer(
            ignoring: _c.saving,
            child: ProfileEditorBody(
              actions: _actions,
              tabs: _tabs,
              showErrors: _showErrors,
              gutter: desktop ? DesktopTokens.pagePadding : 16,
              rails: desktop
                  ? const DesktopProfileBlockRails()
                  : const PhoneProfileBlockRails(),
            ),
          ),
        );
        final title = _l10n.translate('profile_edit');
        return PopScope(
          canPop: !_c.saving && !_c.dirty && _c.written == null,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _close();
          },
          child: desktop
              ? DesktopProfileEditorPage(
                  title: title,
                  saving: _c.saving,
                  enabled: !_c.loading && _c.loadError == null,
                  onClose: _c.saving ? null : _close,
                  onSave: _save,
                  body: body,
                )
              : Scaffold(
                  backgroundColor: context.colors.background,
                  appBar: mbScreenAppBar(
                    title: title,
                    actions: [
                      if (_c.saving)
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 16),
                          child: SizedBox(
                            width: 22,
                            height: 22,
                            child: MbSpinner(),
                          ),
                        )
                      else
                        TextButton(
                          onPressed: _c.loading ? null : _save,
                          child: Text(
                            _l10n.translate('save'),
                            style: AppTypography.sans(
                              color: context.colors.accent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                  body: SafeArea(top: false, bottom: false, child: body),
                ),
        );
      },
    );
  }
}
