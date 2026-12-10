import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/exceptions/app_exceptions.dart';
import 'package:mangabaka_app/core/logging/logging_service.dart';
import 'package:mangabaka_app/features/profile/controllers/profile_header_controller.dart';
import 'package:mangabaka_app/features/profile/models/mb_profile.dart';
import 'package:mangabaka_app/features/profile/models/profile_badge.dart';
import 'package:mangabaka_app/features/profile/models/profile_details.dart';
import 'package:mangabaka_app/features/profile/services/profile_api.dart';

import '../../support/profile_fixtures.dart';

class _FakeProfileApi extends Fake implements ProfileApi {
  Completer<ProfileDetails> mine = Completer();
  Object? badgeError;
  int mineCalls = 0;

  final List<BadgeDefinition> catalog = [
    for (final d in badgeCatalogResponse()['data'] as List)
      BadgeDefinition.fromJson(d as Map<String, dynamic>)!,
  ];

  @override
  Future<ProfileDetails> fetchMine() {
    mineCalls++;
    return mine.future;
  }

  ProfileDetails? saved;
  bool catalogKnown = false;

  @override
  ProfileDetails? cachedMine(String owner) => owner == 'u1' ? saved : null;

  @override
  List<ProfileBadge>? cachedBadges(List<EarnedBadge> earned) =>
      catalogKnown ? ProfileBadge.resolve(earned, catalog) : null;

  @override
  Future<List<ProfileBadge>> resolveBadges(List<EarnedBadge> earned) async {
    if (badgeError case final e?) throw e;
    return ProfileBadge.resolve(earned, catalog);
  }
}

MbProfile _profile({bool withBadges = true}) => MbProfile(
  id: 'u1',
  role: 'user',
  scopes: const [],
  preferredUsername: 'tester',
  badges: withBadges ? EarnedBadge.listFromJson(earnedBadgesJson()) : const [],
);

void main() {
  late _FakeProfileApi api;
  late ProfileHeaderController controller;

  setUp(() async {
    await resetServiceLocator();
    getIt.registerSingleton<LoggingService>(LoggingService());
    api = _FakeProfileApi();
    controller = ProfileHeaderController(api: api);
  });

  tearDown(() {
    controller.dispose();
    return resetServiceLocator();
  });

  test('loads the details and resolves the earned badges', () async {
    final load = controller.load(_profile());
    api.mine.complete(ProfileDetails.fromJson(profileJson()));
    await load;
    expect(controller.details!.links, isNotEmpty);
    expect(controller.badges, hasLength(2));
  });

  test('no earned badges shows none', () async {
    final load = controller.load(_profile(withBadges: false));
    api.mine.complete(ProfileDetails.empty);
    await load;
    expect(controller.badges, isEmpty);
  });

  test(
    'a refreshed profile updates the badges without refetching details',
    () async {
      final load = controller.load(_profile(withBadges: false));
      api.mine.complete(ProfileDetails.empty);
      await load;
      await controller.refreshBadges(_profile());
      expect(controller.badges, hasLength(2));
      expect(api.mineCalls, 1);
    },
  );

  test('a failed refresh keeps what was shown', () async {
    final load = controller.load(_profile());
    api.mine.complete(ProfileDetails.fromJson(profileJson()));
    await load;

    api.mine = Completer()..completeError(NetworkException(message: 'x'));
    api.badgeError = NetworkException(message: 'x');
    await controller.load(_profile());
    expect(controller.details!.bio, isNotNull);
    expect(controller.badges, hasLength(2));
  });

  test(
    'a response landing after clear belongs to the previous account',
    () async {
      final load = controller.load(_profile());
      controller.clear();
      api.mine.complete(ProfileDetails.fromJson(profileJson()));
      await load;
      expect(controller.details, isNull);
      expect(controller.badges, isEmpty);
    },
  );

  test('a response landing after dispose is dropped quietly', () async {
    final other = ProfileHeaderController(api: api);
    final load = other.load(_profile());
    other.dispose();
    api.mine.complete(ProfileDetails.empty);
    await load;
  });

  test('a new screen opens with what the last one showed', () {
    api.saved = ProfileDetails.fromJson(profileJson());
    api.catalogKnown = true;
    final seeded = ProfileHeaderController(api: api, profile: _profile());
    addTearDown(seeded.dispose);
    expect(seeded.details, same(api.saved));
    expect(seeded.badges, hasLength(2));
    expect(api.mineCalls, 0);
  });

  test('another account starts empty', () {
    api.saved = ProfileDetails.fromJson(profileJson());
    final other = ProfileHeaderController(
      api: api,
      profile: _profile().copyWith(id: 'u2'),
    );
    addTearDown(other.dispose);
    expect(other.details, isNull);
    expect(other.badges, isEmpty);
  });

  test('loading shows what the last visit showed while it waits', () {
    api.saved = ProfileDetails.fromJson(profileJson());
    api.catalogKnown = true;
    unawaited(controller.load(_profile()));
    expect(controller.details, same(api.saved));
    expect(controller.badges, hasLength(2));
  });

  test('saved edits show at once and win over a load in flight', () async {
    final load = controller.load(_profile());
    const saved = ProfileDetails(bio: 'Just saved');
    controller.show(saved);
    expect(controller.details, same(saved));
    api.mine.complete(ProfileDetails.fromJson(profileJson()));
    await load;
    expect(controller.details, same(saved));
  });
}
