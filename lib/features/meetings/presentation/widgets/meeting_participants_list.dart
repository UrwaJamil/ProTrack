import 'package:flutter/material.dart';

import '../../../../core/widgets/role_pill.dart';
import '../../../../core/widgets/status_pill.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../auth/data/app_user.dart';
import '../../data/meeting.dart';
import 'meeting_pills.dart';

/// "Participants (n)": organizer first, then by name, each with avatar
/// (photo), name, their Admin / Member pill in the meeting's project and
/// RSVP pill.
class MeetingParticipantsList extends StatelessWidget {
  const MeetingParticipantsList({
    super.key,
    required this.meeting,
    required this.profiles,
    this.roleOf,
  });

  final Meeting meeting;
  final Map<String, AppUser> profiles;

  /// The person's role in the meeting's project (null = unknown, no pill).
  final UserRole? Function(String uid)? roleOf;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final m = meeting;
    String name(String id) => profiles[id]?.name ?? 'Unknown user';
    final ordered = [...m.participantIds]
      ..sort((a, b) {
        if (a == m.organizerId) return -1;
        if (b == m.organizerId) return 1;
        return name(a).toLowerCase().compareTo(name(b).toLowerCase());
      });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                'Participants',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 8),
            LabelPill(label: '${ordered.length}'),
          ],
        ),
        const SizedBox(height: 8),
        Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (final (i, id) in ordered.indexed) ...[
                if (i > 0) const Divider(height: 1),
                ListTile(
                  leading: UserAvatar(uid: id, name: name(id), size: 36),
                  title: Text(
                    name(id),
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: switch (roleOf?.call(id)) {
                    final role? => Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: RolePill(role: role),
                      ),
                    ),
                    null => null,
                  },
                  trailing: RsvpPill(
                    reply: m.rsvpOf(id),
                    organizer: id == m.organizerId,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
