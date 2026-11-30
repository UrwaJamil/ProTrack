import 'package:flutter/material.dart';

/// A decorative sticker (an image in assets/, ~56–64 px), e.g. on the Home
/// boxes. If the file is missing or can't be decoded it falls back to a
/// pastel circle with [fallbackIcon], so it never crashes. Decorative only:
/// hidden from screen readers (the box's title says what it is).
class StickerImage extends StatelessWidget {
  const StickerImage(
    this.asset, {
    super.key,
    required this.fallbackIcon,
    required this.color,
    this.size = 60,
  });

  final String asset;
  final IconData fallbackIcon;

  /// The accent of the fallback circle (drawn as a soft tint).
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: Image.asset(
        asset,
        width: size,
        height: size,
        fit: BoxFit.contain,
        excludeFromSemantics: true,
        errorBuilder: (context, _, _) => _Fallback(
          icon: fallbackIcon,
          color: color,
          size: size,
        ),
      ),
    );
  }
}

class _Fallback extends StatelessWidget {
  const _Fallback({
    required this.icon,
    required this.color,
    required this.size,
  });

  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('sticker-fallback'),
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.35),
        shape: BoxShape.circle,
      ),
      child: Icon(
        icon,
        size: size * 0.5,
        color: Theme.of(context).colorScheme.onSurface,
      ),
    );
  }
}
