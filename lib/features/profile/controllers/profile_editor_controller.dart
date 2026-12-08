import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/profile/models/banner_upload.dart';
import 'package:mangabaka_app/features/profile/models/my_profile_blocks.dart';
import 'package:mangabaka_app/features/profile/models/profile_banner.dart';
import 'package:mangabaka_app/features/profile/models/profile_details.dart';
import 'package:mangabaka_app/features/profile/models/profile_edit_rules.dart';
import 'package:mangabaka_app/features/profile/models/profile_layout_draft.dart';
import 'package:mangabaka_app/features/profile/services/profile_api.dart';
import 'package:mangabaka_app/features/series/models/series_cover.dart';

part 'profile_editor_save_part.dart';

/// What happens to the banner when the editor saves.
sealed class BannerChange {
  const BannerChange();
}

class KeepBanner extends BannerChange {
  const KeepBanner();
}

class UploadBanner extends BannerChange {
  final BannerUpload upload;
  const UploadBanner(this.upload);
}

class PickBanner extends BannerChange {
  final SeriesCover image;
  const PickBanner(this.image);
}

class RemoveBanner extends BannerChange {
  const RemoveBanner();
}

/// Your profile while you edit it. Nothing is sent until [save], which sends the banner upload
/// or removal first and then one PATCH with only the fields that changed.
class ProfileEditorController extends ChangeNotifier {
  ProfileEditorController({required ProfileApi api}) : _api = api {
    bio.addListener(notifyListeners);
  }

  final ProfileApi _api;
  final TextEditingController bio = TextEditingController();
  final List<TextEditingController> _links = [];

  ProfileDetails _details = ProfileDetails.empty;
  MyProfileBlocks _blocks = const MyProfileBlocks();
  ProfileLayoutDraft _layout = ProfileLayoutDraft(const []);
  BannerChange _banner = const KeepBanner();
  ProfileBannerFrame _frame = ProfileBannerFrame.centered;
  ({int? id, String? title}) _bannerSeries = (id: null, title: null);
  bool _automaticLayout = false;
  bool _loading = true;
  bool _saving = false;
  bool _wrote = false;
  Object? _loadError;
  bool _disposed = false;

  bool get loading => _loading;
  bool get saving => _saving;

  /// The profile as saved, once any save step reached the server; null before that.
  ProfileDetails? get written => _wrote ? _details : null;
  Object? get loadError => _loadError;
  ProfileDetails get details => _details;
  MyProfileBlocks get blocks => _blocks;
  ProfileLayoutDraft get layout => _layout;

  /// Only the block types this app can render; others can't be added.
  List<ProfileBlockType> get catalog =>
      _blocks.catalog.where(LayoutItem.supports).toList();
  BannerChange get bannerChange => _banner;
  ProfileBannerFrame get frame => _frame;
  ({int? id, String? title}) get bannerSeries => _bannerSeries;
  List<TextEditingController> get links => List.unmodifiable(_links);
  bool get automaticLayout => _automaticLayout;

  /// The banner as it will be once saved, null for none.
  bool get hasBanner => switch (_banner) {
    KeepBanner() => _details.banner != null,
    RemoveBanner() => false,
    _ => true,
  };

  /// An upload, staged or saved: the only kind that may name its series.
  bool get bannerIsUpload => switch (_banner) {
    UploadBanner() => true,
    KeepBanner() => _details.banner?.source == ProfileBannerSource.upload,
    _ => false,
  };

  Future<void> load() async {
    _loading = true;
    _loadError = null;
    notifyListeners();
    try {
      final (details, blocks) = await (
        _api.fetchMine(),
        _api.fetchMyBlocks(),
      ).wait;
      if (_disposed) return;
      _reset(details);
      _setBlocks(blocks);
    } on ParallelWaitError<
      (ProfileDetails?, MyProfileBlocks?),
      (AsyncError?, AsyncError?)
    > catch (e) {
      final first = (e.errors.$1 ?? e.errors.$2)!;
      LoggingService.logger.warning(
        'Profile editor failed to load',
        first.error,
        first.stackTrace,
      );
      _loadError = first.error;
    }
    if (_disposed) return;
    _loading = false;
    notifyListeners();
  }

  /// After the server refused the layout as older than the one it holds: read it again.
  Future<void> reloadLayout() async {
    final blocks = await _api.fetchMyBlocks();
    if (_disposed) return;
    _setBlocks(blocks);
    notifyListeners();
  }

  void stageUpload(BannerUpload upload) => _stage(UploadBanner(upload));

  void stagePick(SeriesCover image) => _stage(PickBanner(image));

  void stageRemove() {
    _banner = const RemoveBanner();
    _frame = _details.bannerFrame;
    notifyListeners();
  }

  void undoBannerChange() {
    _banner = const KeepBanner();
    _frame = _details.bannerFrame;
    _bannerSeries = _savedUploadSeries;
    notifyListeners();
  }

  /// A new image starts centred: the old frame was for another picture.
  void _stage(BannerChange change) {
    _banner = change;
    _frame = ProfileBannerFrame.centered;
    _bannerSeries = (id: null, title: null);
    notifyListeners();
  }

  void setFrame(ProfileBannerFrame frame) {
    if (frame == _frame) return;
    _frame = frame;
    notifyListeners();
  }

  void setBannerSeries(int? id, String? title) {
    _bannerSeries = (id: id, title: title);
    notifyListeners();
  }

  bool addLink() {
    if (_links.length >= ProfileEditRules.linksMax) return false;
    _links.add(_linkController(''));
    notifyListeners();
    return true;
  }

  void removeLink(int index) {
    _links.removeAt(index).dispose();
    notifyListeners();
  }

  /// Every change to [layout] goes through here, so listeners hear of it.
  void editLayout(void Function(ProfileLayoutDraft draft) edit) {
    edit(_layout);
    _automaticLayout = false;
    notifyListeners();
  }

  void useAutomaticLayout() {
    _automaticLayout = true;
    notifyListeners();
  }

  void keepCustomLayout() {
    _automaticLayout = false;
    notifyListeners();
  }

  int get bioLength => bio.text.trim().length;

  (int, LinkProblem)? get linkProblem =>
      ProfileEditRules.linksProblem([for (final l in _links) l.text]);

  List<LayoutProblem> get layoutProblems => _layout.problems(catalog);

  bool get hasProblems =>
      bioLength > ProfileEditRules.bioMax ||
      linkProblem != null ||
      layoutProblems.isNotEmpty;

  bool get dirty => _banner is! KeepBanner || patchBody().isNotEmpty;

  Map<String, dynamic> patchBody() => _patchBody(this);

  Future<ProfileDetails> save() => _save(this);

  ({int? id, String? title}) get _savedUploadSeries {
    final banner = _details.banner;
    if (banner?.source != ProfileBannerSource.upload) {
      return (id: null, title: null);
    }
    return (id: banner?.series?.id, title: banner?.series?.titles.main);
  }

  void _reset(ProfileDetails details) {
    _details = details;
    bio.text = details.bio ?? '';
    for (final c in _links) {
      c.dispose();
    }
    _links
      ..clear()
      ..addAll(details.links.map(_linkController));
    _banner = const KeepBanner();
    _frame = details.bannerFrame;
    _bannerSeries = _savedUploadSeries;
  }

  void _setBlocks(MyProfileBlocks blocks) {
    _blocks = blocks;
    _layout = ProfileLayoutDraft(blocks.layout);
    _automaticLayout = false;
  }

  void _changed() => notifyListeners();

  TextEditingController _linkController(String text) =>
      TextEditingController(text: text)..addListener(notifyListeners);

  @override
  void dispose() {
    _disposed = true;
    bio.dispose();
    for (final c in _links) {
      c.dispose();
    }
    super.dispose();
  }
}
