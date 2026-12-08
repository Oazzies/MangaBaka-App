import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/profile/models/banner_crop.dart';
import 'package:mangabaka_app/features/profile/models/profile_banner.dart';

void main() {
  group('clamp', () {
    test('keeps x and y within 0-100 and zoom within 10-300', () {
      final f = BannerCrop.clamp(x: -4, y: 140, zoom: 2);
      expect(f, const ProfileBannerFrame(x: 0, y: 100, zoom: 10));
      expect(
        BannerCrop.clamp(x: 101, y: -1, zoom: 999),
        const ProfileBannerFrame(x: 100, y: 0, zoom: 300),
      );
    });

    test('rounds to whole percent', () {
      expect(
        BannerCrop.clamp(x: 49.6, y: 10.4, zoom: 99.5),
        const ProfileBannerFrame(x: 50, y: 10, zoom: 100),
      );
    });
  });

  test('matches the crop the server made for a live banner', () {
    // GET /v2/users/Jippi/profile, 2026-12-08: cx=0% cy=56.99% cw=100% ch=21.93%.
    final crop = BannerCrop.of(
      const Size(1737, 2475),
      const ProfileBannerFrame(x: 50, y: 73, zoom: 80),
    );
    expect(crop.left, closeTo(0, 1e-4));
    expect(crop.top, closeTo(0.5699, 1e-4));
    expect(crop.width, closeTo(1, 1e-4));
    expect(crop.height, closeTo(0.2193, 1e-4));
  });

  test('zoom 100 on a 4:1 image shows all of it', () {
    final crop = BannerCrop.of(
      const Size(400, 100),
      ProfileBannerFrame.centered,
    );
    expect(crop, const Rect.fromLTWH(0, 0, 1, 1));
  });

  test('the crop centre lands in the box centre', () {
    const box = Size(400, 100);
    final rect = BannerCrop.displayRect(
      const Size(1000, 1000),
      const ProfileBannerFrame(x: 0, y: 0, zoom: 100),
      box,
    );
    expect(rect.left, closeTo(0, 1e-6));
    expect(rect.top, closeTo(0, 1e-6));
    expect(rect.width, closeTo(400, 1e-6));
  });

  test('dragging up moves the frame down the image, within bounds', () {
    const image = Size(1000, 1000);
    const box = Size(400, 100);
    final down = BannerCrop.panned(
      image,
      ProfileBannerFrame.centered,
      const Offset(0, -30),
      box,
    );
    expect(down.y, greaterThan(50));
    expect(down.x, 50);
    final far = BannerCrop.panned(image, down, const Offset(0, -9999), box);
    expect(far.y, 100);
  });

  test('zoomed scales and clamps', () {
    expect(BannerCrop.zoomed(ProfileBannerFrame.centered, 1.5).zoom, 150);
    expect(BannerCrop.zoomed(ProfileBannerFrame.centered, 10).zoom, 300);
  });
}
