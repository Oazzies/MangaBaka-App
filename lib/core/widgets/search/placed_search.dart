import 'package:flutter/widgets.dart';
import 'package:mangabaka_app/core/settings/settings_enums.dart';
import 'package:mangabaka_app/core/settings/settings_manager.dart';
import 'package:mangabaka_app/core/widgets/search/ghost_text_editing_controller.dart';

/// A search field that is always in view, or hides behind an icon, as the user chose.
abstract class PlacedSearch extends ChangeNotifier {
  /// [text] stays the caller's when it is given.
  PlacedSearch({GhostTextEditingController? text})
    : text = text ?? GhostTextEditingController(),
      _ownsText = text == null {
    focus.addListener(notifyListeners);
    SettingsManager().addListener(followPosition);
  }

  final GhostTextEditingController text;
  final bool _ownsText;
  final FocusNode focus = FocusNode();

  /// Keeps what is typed when a rotation or a setting moves the field to another row.
  final GlobalKey fieldKey = GlobalKey();

  bool _opened = false;

  SearchBarPosition get position;

  /// Whether what is on screen is the answer to a search.
  bool get isInUse;

  bool get hides => position == SearchBarPosition.icon;

  /// False only while the field hides behind its icon.
  bool get isShown => !hides || _opened;

  /// Back leaves the search before it leaves the screen.
  bool get isActive => focus.hasFocus || isInUse || (hides && _opened);

  /// A search in progress stays open when its field moves behind the icon.
  @protected
  void followPosition() => _opened = hides && (_opened || isInUse);

  void open() {
    _opened = hides;
    notifyListeners();
    focus.requestFocus();
  }

  @protected
  void close() {
    focus.unfocus();
    text
      ..clearGhost()
      ..clear();
    _opened = false;
  }

  @override
  void dispose() {
    SettingsManager().removeListener(followPosition);
    focus
      ..removeListener(notifyListeners)
      ..dispose();
    if (_ownsText) text.dispose();
    super.dispose();
  }
}
