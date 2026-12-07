import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

import '../../auth/application/auth_controller.dart';

/// The stored photo: a [profilePhotoSize]-px square JPEG, base64, at most
/// [maxPhotoB64Length] characters (the rules' cap).
const profilePhotoSize = 160;
const maxPhotoB64Length = 20000;

/// JPEG qualities tried in turn until the base64 fits the cap.
const _qualities = [70, 55, 40];

/// The picked file isn't an image this app can read.
class InvalidPhotoException implements Exception {
  const InvalidPhotoException();

  @override
  String toString() => "That file isn't a readable image.";
}

/// Even at the lowest quality the photo is over the cap (very unusual
/// for 160 px).
class PhotoTooLargeException implements Exception {
  const PhotoTooLargeException();

  @override
  String toString() => 'That photo is too detailed to store.';
}

/// [bytes] (any format `package:image` decodes) → the stored photo:
/// EXIF-rotated, center-cropped to a square, resized to 160×160, JPEG at
/// quality 70 (55, then 40 if needed), base64 (starts with "/9j/").
/// Pure and synchronous, so it runs in an isolate via [compute].
/// [maxLength] is the cap (the rules' 20,000; smaller only in tests).
String processProfilePhoto(
  Uint8List bytes, {
  int maxLength = maxPhotoB64Length,
}) {
  final img.Image? decoded;
  try {
    decoded = img.decodeImage(bytes);
  } catch (_) {
    throw const InvalidPhotoException();
  }
  if (decoded == null) throw const InvalidPhotoException();
  final square = img.copyResizeCropSquare(
    img.bakeOrientation(decoded),
    size: profilePhotoSize,
  );
  for (final quality in _qualities) {
    final b64 = base64Encode(img.encodeJpg(square, quality: quality));
    if (b64.length <= maxLength) return b64;
  }
  throw const PhotoTooLargeException();
}

typedef PickPhoto = Future<Uint8List?> Function();
typedef ProcessPhoto = Future<String> Function(Uint8List bytes);

/// Opens the gallery (only), pre-shrunk natively to ≤ 1024 px; null when
/// the user cancels. Overridden in tests and the dev preview.
final profilePhotoPickerProvider = Provider<PickPhoto>(
  (ref) => () async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 90,
    );
    return file?.readAsBytes();
  },
);

/// Runs [processProfilePhoto] off the UI thread (on the web, `compute`
/// runs it inline). Overridable in tests.
final profilePhotoProcessorProvider = Provider<ProcessPhoto>(
  (ref) =>
      (bytes) => compute(processProfilePhoto, bytes),
);

enum PhotoOutcome { cancelled, updated, removed, failed }

/// The Profile header's photo actions; `state` is true while saving.
final profilePhotoControllerProvider =
    NotifierProvider.autoDispose<ProfilePhotoController, bool>(
      ProfilePhotoController.new,
    );

class ProfilePhotoController extends Notifier<bool> {
  /// The last failed upload or removal, re-run by [retry].
  Future<PhotoOutcome> Function()? _failed;

  /// Whether [retry] has something to re-run (a failed upload / removal,
  /// not an unreadable image).
  bool get canRetry => _failed != null;

  @override
  bool build() => false;

  /// Gallery → process → upload. Cancelling is a no-op.
  Future<PhotoOutcome> chooseFromGallery() async {
    if (state) return PhotoOutcome.cancelled;
    final bytes = await ref.read(profilePhotoPickerProvider)();
    if (bytes == null || !ref.mounted) return PhotoOutcome.cancelled;
    state = true;
    final String b64;
    try {
      b64 = await ref.read(profilePhotoProcessorProvider)(bytes);
    } catch (e) {
      debugPrint('profile photo processing failed: $e');
      _failed = null;
      if (ref.mounted) state = false;
      return PhotoOutcome.failed;
    }
    return _run(() async {
      await ref.read(authControllerProvider.notifier).updatePhoto(b64);
      return PhotoOutcome.updated;
    });
  }

  Future<PhotoOutcome> remove() async {
    if (state) return PhotoOutcome.cancelled;
    return _run(() async {
      await ref.read(authControllerProvider.notifier).removePhoto();
      return PhotoOutcome.removed;
    });
  }

  Future<PhotoOutcome> retry() async {
    final action = _failed;
    if (action == null || state) return PhotoOutcome.cancelled;
    return _run(action);
  }

  Future<PhotoOutcome> _run(Future<PhotoOutcome> Function() action) async {
    state = true;
    try {
      final outcome = await action();
      _failed = null;
      return outcome;
    } catch (e) {
      debugPrint('profile photo save failed: $e');
      _failed = action;
      return PhotoOutcome.failed;
    } finally {
      if (ref.mounted) state = false;
    }
  }
}
