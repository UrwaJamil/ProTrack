import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:team_project_manager/core/widgets/user_avatar.dart';
import 'package:team_project_manager/features/auth/data/app_user.dart';
import 'package:team_project_manager/features/profile/application/profile_photo.dart';
import 'package:team_project_manager/features/profile/application/profile_photo_payloads.dart';

/// [w]×[h], left half [left], right half [right].
img.Image _split(int w, int h, img.Color left, img.Color right) {
  final image = img.Image(width: w, height: h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      image.setPixel(x, y, x < w / 2 ? left : right);
    }
  }
  return image;
}

img.Image _decodeB64(String b64) => img.decodeJpg(base64Decode(b64))!;

void main() {
  final red = img.ColorRgb8(220, 30, 30);
  final blue = img.ColorRgb8(30, 30, 220);

  group('processProfilePhoto', () {
    test('a large PNG → 160×160 JPEG base64 within the cap', () {
      final png = img.encodePng(_split(1200, 600, red, blue));
      final b64 = processProfilePhoto(Uint8List.fromList(png));
      expect(b64, startsWith('/9j/'));
      expect(b64.length, lessThanOrEqualTo(maxPhotoB64Length));
      final out = _decodeB64(b64);
      expect(out.width, profilePhotoSize);
      expect(out.height, profilePhotoSize);
    });

    test('a large JPEG is center-cropped (the middle stays)', () {
      // 900×300: left third red, middle blue, right third red → the
      // center square is blue.
      final image = img.Image(width: 900, height: 300);
      for (var y = 0; y < 300; y++) {
        for (var x = 0; x < 900; x++) {
          image.setPixel(x, y, x >= 300 && x < 600 ? blue : red);
        }
      }
      final b64 = processProfilePhoto(img.encodeJpg(image, quality: 95));
      final out = _decodeB64(b64);
      final left = out.getPixel(5, 80);
      final right = out.getPixel(154, 80);
      expect(left.b, greaterThan(left.r));
      expect(right.b, greaterThan(right.r));
    });

    test('EXIF orientation is applied before cropping', () {
      // Left red / right blue, tagged "rotate 90° clockwise": upright it
      // is red on top, blue at the bottom.
      final image = _split(300, 300, red, blue);
      image.exif.imageIfd.orientation = 6;
      final b64 = processProfilePhoto(img.encodeJpg(image, quality: 95));
      final out = _decodeB64(b64);
      final top = out.getPixel(80, 10);
      final bottom = out.getPixel(80, 150);
      expect(top.r, greaterThan(top.b));
      expect(bottom.b, greaterThan(bottom.r));
    });

    test('steps the JPEG quality down until it fits, else fails', () {
      // Noise compresses badly: at quality 70 it's well over 8,000.
      final rnd = Random(1);
      final noise = img.Image(width: 160, height: 160);
      for (final p in noise) {
        p.setRgb(rnd.nextInt(256), rnd.nextInt(256), rnd.nextInt(256));
      }
      final bytes = img.encodePng(noise);
      final q70 = base64Encode(img.encodeJpg(noise, quality: 70)).length;
      final q40 = base64Encode(img.encodeJpg(noise, quality: 40)).length;
      expect(q40, lessThan(q70));
      // A cap between the two: only a lower quality fits.
      final b64 = processProfilePhoto(bytes, maxLength: q70 - 1);
      expect(b64.length, lessThan(q70));
      // A cap below even quality 40: too large.
      expect(
        () => processProfilePhoto(bytes, maxLength: q40 ~/ 4),
        throwsA(isA<PhotoTooLargeException>()),
      );
    });

    test('bytes that are not an image are refused', () {
      expect(
        () => processProfilePhoto(Uint8List.fromList(utf8.encode('hello'))),
        throwsA(isA<InvalidPhotoException>()),
      );
      expect(
        () => processProfilePhoto(Uint8List(0)),
        throwsA(isA<InvalidPhotoException>()),
      );
    });
  });

  group('payloads', () {
    test('set / remove touch only photoB64', () {
      expect(setPhotoUpdate('/9j/AAAA'), {'photoB64': '/9j/AAAA'});
      expect(removePhotoUpdate(delete: 'DELETE'), {'photoB64': 'DELETE'});
    });
  });

  group('AppUser.photoB64', () {
    final base = AppUser(
      uid: 'u',
      name: 'U',
      email: 'u@example.com',
      defaultRole: UserRole.member,
      skillTags: const [],
      createdAt: DateTime(2026),
    );

    test('omitted from toMap when unset (signup), kept when set', () {
      expect(base.toMap().containsKey('photoB64'), isFalse);
      final withPhoto = base.copyWith(photoB64: '/9j/AAAA');
      expect(withPhoto.toMap()['photoB64'], '/9j/AAAA');
      expect(
        AppUser.fromMap('u', {
          ...withPhoto.toMap(),
          'createdAt': Timestamp.fromDate(DateTime(2026)),
        }).photoB64,
        '/9j/AAAA',
      );
    });

    test('clearPhoto removes it; other edits keep it', () {
      final withPhoto = base.copyWith(photoB64: '/9j/AAAA');
      expect(withPhoto.copyWith(name: 'New').photoB64, '/9j/AAAA');
      expect(withPhoto.copyWith(clearPhoto: true).photoB64, isNull);
      expect(
        AppUser.fromMap('u', {...base.toMap(), 'photoB64': ''}).photoB64,
        isNull,
      );
    });
  });

  group('AvatarImageCache', () {
    setUp(AvatarImageCache.clear);

    test('decodes once: the same photo gives the same image', () {
      final b64 = base64Encode(img.encodeJpg(_split(4, 4, red, blue)));
      final a = AvatarImageCache.imageFor('u1', b64);
      final b = AvatarImageCache.imageFor('u1', b64);
      expect(a, isNotNull);
      expect(identical(a, b), isTrue);
      final other = AvatarImageCache.imageFor('u2', b64);
      expect(identical(a, other), isFalse);
    });

    test('invalid base64 gives null (initials); at most 200 entries', () {
      expect(AvatarImageCache.imageFor('u', '%%%not base64%%%'), isNull);
      final b64 = base64Encode(img.encodeJpg(_split(4, 4, red, blue)));
      for (var i = 0; i < 250; i++) {
        AvatarImageCache.imageFor('u$i', b64);
      }
      expect(AvatarImageCache.length, AvatarImageCache.maxEntries);
    });
  });
}
