import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme_mode_controller.dart';
import 'widgets/settings_list.dart';

/// Appearance (both roles): Light / Dark / System, saved with the existing
/// theme setting (`themeModeProvider`, shared_preferences).
class AppearanceScreen extends ConsumerWidget {
  const AppearanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    final controller = ref.read(themeModeProvider.notifier);
    return Scaffold(
      appBar: AppBar(title: const Text('Appearance')),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: RadioGroup<ThemeMode>(
            groupValue: mode,
            onChanged: (m) {
              if (m != null) controller.setThemeMode(m);
            },
            child: ListView(
              children: [
                for (final (m, icon, hint) in [
                  (ThemeMode.light, Icons.light_mode_outlined, null),
                  (ThemeMode.dark, Icons.dark_mode_outlined, null),
                  (
                    ThemeMode.system,
                    Icons.settings_suggest_outlined,
                    'Match your device',
                  ),
                ])
                  RadioListTile<ThemeMode>(
                    key: ValueKey('appearance-${m.name}'),
                    value: m,
                    secondary: Icon(icon),
                    title: Text(themeModeLabel(m)),
                    subtitle: hint == null ? null : Text(hint),
                    controlAffinity: ListTileControlAffinity.trailing,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
