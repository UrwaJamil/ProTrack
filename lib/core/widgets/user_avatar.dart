import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../features/auth/application/user_photo_provider.dart';
import '../../features/auth/data/app_user.dart';

/// Up to two initials from a display name ("Ada Lovelace" → "AL").
String initialsFor(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
  final letters = parts.take(2).map((p) => p.characters.first.toUpperCase());
  final result = letters.join();
  return result.isEmpty ? '?' : result;
}

/// Decoded avatar photos, so a photo is decoded once (not on every
/// rebuild or scroll) and the same [MemoryImage] — and Flutter's image
/// cache entry — is reused. Least recently used first; at most 200.
abstract final class AvatarImageCache {
  static const maxEntries = 200;
  // Map literals keep insertion order, so the first key is the oldest.
  static final _images = <String, MemoryImage>{};

  /// The image for [photoB64], or null if it isn't valid base64.
  static MemoryImage? imageFor(String uid, String photoB64) {
    final key = '$uid:${photoB64.length}:${photoB64.hashCode}';
    final hit = _images.remove(key);
    if (hit != null) return _images[key] = hit;
    final MemoryImage image;
    try {
      image = MemoryImage(base64Decode(photoB64));
    } on FormatException {
      return null;
    }
    _images[key] = image;
    if (_images.length > maxEntries) _images.remove(_images.keys.first);
    return image;
  }

  @visibleForTesting
  static int get length => _images.length;

  @visibleForTesting
  static void clear() => _images.clear();
}

/// A person's avatar everywhere in the app: their profile photo when they
/// have one, else their initials in a circle colored from [uid] (the same
/// color everywhere).
///
/// - `UserAvatar.user(user)` when the [AppUser] is at hand: uses its
///   `photoB64`, no extra read.
/// - `UserAvatar(uid:, name:)` otherwise: looks the photo up with
///   `userPhotoProvider` (mine live; others once per session). It shows
///   the initials while that loads or if it fails, never a spinner.
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.uid,
    required this.name,
    this.size = 36,
    this.ringColor,
  }) : _photoB64 = null,
       _photoKnown = false;

  UserAvatar.user(
    AppUser user, {
    super.key,
    this.size = 36,
    this.ringColor,
  }) : uid = user.uid,
       name = user.name,
       _photoB64 = user.photoB64,
       _photoKnown = true;

  /// `.user` once [user] (e.g. a loaded profile) is known, else the
  /// lookup form for [uid] / [name].
  factory UserAvatar.maybeUser(
    AppUser? user, {
    Key? key,
    required String uid,
    required String name,
    double size = 36,
    Color? ringColor,
  }) => user != null
      ? UserAvatar.user(user, key: key, size: size, ringColor: ringColor)
      : UserAvatar(
          key: key,
          uid: uid,
          name: name,
          size: size,
          ringColor: ringColor,
        );

  final String uid;
  final String name;
  final double size;

  /// Draws a 2px ring (e.g. the card surface) so overlapping avatars separate.
  final Color? ringColor;

  final String? _photoB64;

  /// False: look the photo up by [uid].
  final bool _photoKnown;

  @override
  Widget build(BuildContext context) {
    if (_photoKnown) return _view(context, _photoB64);
    return Consumer(
      builder: (context, ref, _) =>
          _view(context, ref.watch(userPhotoProvider(uid)).value),
    );
  }

  Widget _view(BuildContext context, String? photoB64) {
    final image = photoB64 == null
        ? null
        : AvatarImageCache.imageFor(uid, photoB64);
    final initials = _Initials(uid: uid, name: name, size: size);
    if (image == null) return _ring(initials);
    return _ring(
      ClipOval(
        child: Image(
          key: const ValueKey('avatar-photo'),
          image: image,
          width: size,
          height: size,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          semanticLabel: name,
          errorBuilder: (_, _, _) => initials,
        ),
      ),
    );
  }

  /// The optional ring, painted over the avatar's edge (as before), so
  /// the avatar keeps its full size.
  Widget _ring(Widget child) => Container(
    width: size,
    height: size,
    foregroundDecoration: ringColor == null
        ? null
        : BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: ringColor!, width: 2),
          ),
    child: child,
  );
}

class _Initials extends StatelessWidget {
  const _Initials({required this.uid, required this.name, required this.size});

  final String uid;
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).appColors.avatarColors;
    final index = uid.codeUnits.fold<int>(0, (a, b) => a + b) % colors.length;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: colors[index], shape: BoxShape.circle),
      child: Text(
        initialsFor(name),
        semanticsLabel: name,
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.38,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Overlapping avatars with a "+N" badge once there are more than [max].
class AvatarStack extends StatelessWidget {
  const AvatarStack({
    super.key,
    required this.people,
    this.max = 3,
    this.size = 28,
  });

  final List<({String uid, String name})> people;
  final int max;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ring = theme.colorScheme.surface;
    final shown = people.take(max).toList();
    final extra = people.length - shown.length;
    final overlap = size * 0.3;
    final items = <Widget>[
      for (final p in shown)
        UserAvatar(uid: p.uid, name: p.name, size: size, ringColor: ring),
      if (extra > 0)
        Container(
          height: size,
          constraints: BoxConstraints(minWidth: size),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: theme.appColors.chipBackground,
            borderRadius: BorderRadius.circular(size),
            border: Border.all(color: ring, width: 2),
          ),
          child: Text(
            '+$extra',
            style: TextStyle(
              color: theme.appColors.chipText,
              fontSize: size * 0.38,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
    ];
    return Semantics(
      label: '${people.length} ${people.length == 1 ? 'member' : 'members'}',
      excludeSemantics: true,
      // Every item but the last gets a slot narrower than itself, so the
      // next one paints over its right edge. Only avatars (fixed width)
      // are ever shrunk; the "+N" badge is always last.
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < items.length; i++)
            if (i < items.length - 1)
              Align(
                alignment: Alignment.centerLeft,
                widthFactor: (size - overlap) / size,
                child: items[i],
              )
            else
              items[i],
        ],
      ),
    );
  }
}
