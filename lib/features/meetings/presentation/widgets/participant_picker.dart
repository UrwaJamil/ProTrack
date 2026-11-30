import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../auth/data/app_user.dart';
import '../../../projects/application/projects_providers.dart';
import '../../../projects/data/project.dart';
import '../../application/meeting_validation.dart';

/// Pick participants from [project]'s people. The organizer is always
/// invited, shown first as a fixed "You (organizer)" chip, and doesn't
/// count toward the minimum. Takes part in [Form] validation (at least one
/// other person, when [requireOne]).
class ParticipantPicker extends ConsumerWidget {
  const ParticipantPicker({
    super.key,
    required this.project,
    required this.organizerUid,
    required this.selected,
    required this.onChanged,
    this.enabled = true,
    this.requireOne = true,
  });

  final Project project;
  final String organizerUid;
  final List<String> selected;
  final ValueChanged<List<String>> onChanged;
  final bool enabled;

  /// See [validateMeetingParticipants].
  final bool requireOne;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final async = ref.watch(
      userProfilesProvider(profilesKey(project.memberIds)),
    );
    final profiles = async.value ?? const <String, AppUser>{};
    String name(String id) => profiles[id]?.name ?? 'Unknown user';
    final people = [
      for (final id in project.memberIds)
        if (id != organizerUid) id,
    ]..sort((a, b) => name(a).toLowerCase().compareTo(name(b).toLowerCase()));

    return FormField<List<String>>(
      // Once touched, re-checks on every change, so the error clears as
      // soon as someone is selected.
      autovalidateMode: AutovalidateMode.onUserInteraction,
      validator: (_) =>
          validateMeetingParticipants(selected, requireOne: requireOne),
      builder: (field) {
        void set(List<String> ids) {
          onChanged(ids);
          field.didChange(null);
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (async.isLoading && profiles.isEmpty)
              const Padding(
                padding: EdgeInsets.all(12),
                child: Center(child: CircularProgressIndicator()),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _OrganizerChip(
                    uid: organizerUid,
                    name: profiles[organizerUid]?.name ?? 'You',
                  ),
                  for (final id in people)
                    _PersonChip(
                      uid: id,
                      name: name(id),
                      selected: selected.contains(id),
                      onSelected: enabled
                          ? (on) => set(
                              on
                                  ? [...selected, id]
                                  : selected.where((s) => s != id).toList(),
                            )
                          : null,
                    ),
                ],
              ),
            if (!async.isLoading && people.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Add people to this project first.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            if (field.hasError)
              Padding(
                padding: const EdgeInsets.only(top: 6, left: 12),
                child: Text(
                  field.errorText!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _PersonChip extends StatelessWidget {
  const _PersonChip({
    required this.uid,
    required this.name,
    required this.selected,
    required this.onSelected,
  });

  final String uid;
  final String name;
  final bool selected;
  final ValueChanged<bool>? onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final appColors = theme.appColors;
    return FilterChip(
      avatar: UserAvatar(uid: uid, name: name, size: 24),
      label: Text(name),
      selected: selected,
      onSelected: onSelected,
      showCheckmark: false,
      selectedColor: appColors.chipBackground,
      backgroundColor: theme.colorScheme.surface,
      side: BorderSide(
        color: selected
            ? theme.colorScheme.secondary
            : theme.colorScheme.outline,
        width: selected ? 1.5 : 1,
      ),
      labelStyle: theme.textTheme.labelLarge?.copyWith(
        color: selected ? appColors.chipText : theme.colorScheme.onSurface,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
    );
  }
}

/// The organizer: always invited, so a fixed chip in the selected style
/// (not a toggle).
class _OrganizerChip extends StatelessWidget {
  const _OrganizerChip({required this.uid, required this.name});

  final String uid;
  final String name;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final appColors = theme.appColors;
    return Chip(
      avatar: UserAvatar(uid: uid, name: name, size: 24),
      label: const Text('You (organizer)'),
      backgroundColor: appColors.chipBackground,
      side: BorderSide(color: theme.colorScheme.secondary, width: 1.5),
      labelStyle: theme.textTheme.labelLarge?.copyWith(
        color: appColors.chipText,
        fontWeight: FontWeight.w700,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
    );
  }
}
