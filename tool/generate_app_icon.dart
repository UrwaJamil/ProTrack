// Builds the app icon sources in assets/icon/ from assets/Logo.png (which
// is never modified). Run from the project root:
//
//   dart run tool/generate_app_icon.dart
//   dart run flutter_launcher_icons
//
// Logo.png is 1536x1024 with a transparent background: the "P" mark (light
// blue-grey, its dark inner shapes transparent) sits at x 492-1050,
// y 147-682, above a faint embedded "ProTrack" wordmark (from y ~733) that
// would be unreadable at icon size. So the icon uses the mark only:
//
// - assets/icon/icon.png: 1024x1024, opaque navy (#27374D) with the mark
//   centered at 66 % of the canvas (Android legacy launcher icon and the
//   web favicon / PWA icons; 66 % also keeps it inside the 80 % maskable
//   safe zone).
// - assets/icon/icon_foreground.png: 1024x1024, transparent, the mark at
//   60 % (Android adaptive-icon foreground; the launcher's mask crops the
//   outer edges, the background color comes from adaptive_icon_background).
import 'dart:io';
import 'dart:math' as math;

import 'package:image/image.dart' as img;

/// The mark's opaque bounds in Logo.png (alpha >= 128, above the wordmark).
const _markLeft = 492;
const _markTop = 147;
const _markRight = 1050;
const _markBottom = 682;

const _size = 1024;

void main() {
  final logo = img.decodePng(File('assets/Logo.png').readAsBytesSync());
  if (logo == null) {
    stderr.writeln('assets/Logo.png could not be decoded');
    exit(1);
  }
  final mark = img.copyCrop(
    logo,
    x: _markLeft,
    y: _markTop,
    width: _markRight - _markLeft + 1,
    height: _markBottom - _markTop + 1,
  );
  Directory('assets/icon').createSync(recursive: true);

  final icon = _canvas(img.ColorRgba8(0x27, 0x37, 0x4D, 255));
  _placeCentered(icon, mark, fraction: 0.66);
  File('assets/icon/icon.png').writeAsBytesSync(img.encodePng(icon));

  final foreground = _canvas(img.ColorRgba8(0, 0, 0, 0));
  _placeCentered(foreground, mark, fraction: 0.60);
  File(
    'assets/icon/icon_foreground.png',
  ).writeAsBytesSync(img.encodePng(foreground));

  stdout.writeln('Wrote assets/icon/icon.png and icon_foreground.png');
}

img.Image _canvas(img.Color fill) =>
    img.fill(img.Image(width: _size, height: _size, numChannels: 4), color: fill);

/// Scales [mark] so its longer side is [fraction] of the canvas, then
/// alpha-blends it into the center of [canvas].
void _placeCentered(
  img.Image canvas,
  img.Image mark, {
  required double fraction,
}) {
  final scale = _size * fraction / math.max(mark.width, mark.height);
  final scaled = img.copyResize(
    mark,
    width: (mark.width * scale).round(),
    height: (mark.height * scale).round(),
    interpolation: img.Interpolation.cubic,
  );
  img.compositeImage(
    canvas,
    scaled,
    dstX: (_size - scaled.width) ~/ 2,
    dstY: (_size - scaled.height) ~/ 2,
  );
}
