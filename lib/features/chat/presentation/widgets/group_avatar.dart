import 'package:flutter/material.dart';

import '../../../../app/theme.dart';

/// A group's avatar: the groups icon in a circle, in the chip colors.
class GroupAvatar extends StatelessWidget {
  const GroupAvatar({super.key, this.size = 52});

  final double size;

  @override
  Widget build(BuildContext context) {
    final appColors = Theme.of(context).appColors;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: appColors.chipBackground,
        shape: BoxShape.circle,
      ),
      child: Icon(
        Icons.groups,
        size: size * 0.55,
        color: appColors.chipText,
        semanticLabel: 'Group',
      ),
    );
  }
}

/// The color a person's name has above their group bubbles: the same as
/// their avatar (by uid, from `AppColors.avatarColors`).
Color senderColor(BuildContext context, String uid) {
  final colors = Theme.of(context).appColors.avatarColors;
  final index = uid.codeUnits.fold<int>(0, (a, b) => a + b) % colors.length;
  return colors[index];
}

/// "Ayesha Noor" → "Ayesha".
String firstNameOf(String name) {
  final parts = name.trim().split(RegExp(r'\s+'));
  return parts.isEmpty || parts.first.isEmpty ? name : parts.first;
}
