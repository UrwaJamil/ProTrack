import 'dart:convert';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../../features/auth/data/app_user.dart';
import 'mock_people.dart';

/// Tiny generated profile photos for the dev preview (no image assets):
/// a two-color gradient with a lighter circle, encoded like the app does
/// (160 px JPEG, quality 70, base64).
abstract final class MockPhotos {
  /// Hamza and Sara have photos; Tariq and Ayesha (the preview's "me")
  /// don't, so the upload can be tried from the Profile tab.
  static final _colors = {
    MockPeople.hamza: ((30, 90, 160), (120, 200, 230)),
    MockPeople.sara: ((150, 40, 90), (240, 160, 120)),
  };

  static final _cache = <String, String>{};

  /// [people] with the mock photo set for those who have one.
  static List<AppUser> withPhotos(List<AppUser> people) => [
    for (final p in people)
      _colors.containsKey(p.uid) ? p.copyWith(photoB64: photoFor(p.uid)) : p,
  ];

  static String photoFor(String uid) => _cache.putIfAbsent(uid, () {
    final (from, to) = _colors[uid] ?? ((60, 60, 60), (200, 200, 200));
    final image = _gradient(160, 160, from, to);
    return base64Encode(img.encodeJpg(image, quality: 70));
  });

  /// What the preview's "Choose from gallery" returns: a 400×300 JPEG (not
  /// square, so the center-crop runs).
  static Uint8List pickedImage() => img.encodeJpg(
    _gradient(400, 300, (20, 140, 110), (250, 220, 120)),
    quality: 90,
  );

  static img.Image _gradient(
    int w,
    int h,
    (int, int, int) from,
    (int, int, int) to,
  ) {
    final image = img.Image(width: w, height: h);
    for (var y = 0; y < h; y++) {
      final t = y / (h - 1);
      final r = (from.$1 + (to.$1 - from.$1) * t).round();
      final g = (from.$2 + (to.$2 - from.$2) * t).round();
      final b = (from.$3 + (to.$3 - from.$3) * t).round();
      for (var x = 0; x < w; x++) {
        image.setPixelRgb(x, y, r, g, b);
      }
    }
    final size = (w < h ? w : h) ~/ 3;
    img.fillCircle(
      image,
      x: w ~/ 2,
      y: h * 2 ~/ 5,
      radius: size ~/ 2,
      color: img.ColorRgb8(245, 245, 245),
    );
    return image;
  }
}
