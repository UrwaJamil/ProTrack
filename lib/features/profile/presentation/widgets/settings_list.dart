import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme_mode_controller.dart';
import '../../../auth/application/auth_controller.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../auth/presentation/widgets/sign_out_button.dart';
import '../settings_paths.dart';
import 'settings_row.dart';

/// "System", "Light", "Dark".
String themeModeLabel(ThemeMode mode) => switch (mode) {
  ThemeMode.system => 'System',
  ThemeMode.light => 'Light',
  ThemeMode.dark => 'Dark',
};

/// The Profile tab's settings below the header, grouped like Instagram's:
///
/// | Section              | Admin                                   | Member         |
/// |----------------------|-----------------------------------------|----------------|
/// | How you use ProTrack | Appearance                              | Appearance     |
/// | Your team            | Team members, Meeting records           | —              |
/// | Insights             | Analytics & reports, Monthly leave      | Monthly leave  |
/// | Login and security   | Change password                         | Change password|
///
/// then Sign out (red) at the very bottom. Thin dividers only between
/// sections.
class SettingsList extends ConsumerWidget {
  const SettingsList({super.key, required this.isAdmin});

  final bool isAdmin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    final hasPassword = _hasPassword(ref);
    final sections = <(String, List<Widget>)>[
      (
        'How you use ProTrack',
        [
          SettingsRow(
            icon: Icons.palette_outlined,
            title: 'Appearance',
            subtitle: themeModeLabel(mode),
            onTap: () => context.push(appearancePath),
          ),
        ],
      ),
      if (isAdmin)
        (
          'Your team',
          [
            SettingsRow(
              icon: Icons.groups_outlined,
              title: 'Team members',
              subtitle: 'Everyone on ProTrack',
              onTap: () => context.push(allMembersPath),
            ),
            SettingsRow(
              icon: Icons.description_outlined,
              title: 'Meeting records',
              subtitle: 'Transcripts and notes of meetings you host',
              onTap: () => context.push(meetingRecordsPath),
            ),
          ],
        ),
      (
        'Insights',
        [
          if (isAdmin)
            SettingsRow(
              icon: Icons.insights_outlined,
              title: 'Analytics & reports',
              onTap: () => context.push('/leader/analytics'),
            ),
          SettingsRow(
            icon: Icons.event_note_outlined,
            title: 'Monthly leave',
            subtitle: isAdmin ? 'Requests you approve' : 'Your leave by month',
            onTap: () => context.push(monthlyLeavePath),
          ),
        ],
      ),
      (
        'Login and security',
        [
          SettingsRow(
            icon: Icons.lock_outline,
            title: 'Change password',
            subtitle: hasPassword
                ? null
                : "You sign in with Google, so there's no password to change",
            onTap: hasPassword ? () => context.push(changePasswordPath) : null,
          ),
        ],
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, (title, rows)) in sections.indexed) ...[
          if (i > 0) const SettingsSectionDivider(),
          SettingsSectionHeader(title),
          ...rows,
        ],
        const SettingsSectionDivider(),
        SettingsRow(
          key: const ValueKey('settings-sign-out'),
          icon: Icons.logout,
          title: 'Sign out',
          destructive: true,
          onTap: () => confirmAndSignOut(context, ref),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  /// Google-only accounts have no password. Rebuilt when the signed-in
  /// user changes (e.g. the session restores after the first build).
  bool _hasPassword(WidgetRef ref) {
    try {
      ref.watch(authControllerProvider.select((s) => s.user?.uid));
    } catch (_) {
      // Auth not available (tests without it): just read the repository.
    }
    try {
      return ref.read(authRepositoryProvider).hasPasswordProvider;
    } catch (_) {
      return true;
    }
  }
}
