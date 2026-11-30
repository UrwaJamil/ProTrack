import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../features/auth/data/app_user.dart';

/// "Admin" / "Member" pill for a person's default role: primary for
/// Admins, the chip colors for Members (same look as the project members
/// list). Shows [UserRole.label], never the stored value.
class RolePill extends StatelessWidget {
  const RolePill({super.key, required this.role});

  final UserRole role;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (bg, fg) = role == UserRole.leader
        ? (theme.colorScheme.primary, theme.colorScheme.onPrimary)
        : (theme.appColors.chipBackground, theme.appColors.chipText);
    // Center(widthFactor: 1) keeps the pill as wide as its label, also in
    // slots with loose or tight width (e.g. a ListTile's trailing).
    return Container(
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Center(
        widthFactor: 1,
        child: Text(
          role.label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: fg,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
