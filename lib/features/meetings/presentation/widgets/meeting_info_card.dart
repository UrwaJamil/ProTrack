import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/widgets/user_avatar.dart';
import '../../application/meeting_timing.dart';
import '../../data/meeting.dart';

/// Start date and time, project, organizer (with their avatar), and either
/// "Video call in ProTrack" (in-app meetings) or the external link (with
/// Copy link). The end time and location aren't shown (older meetings keep
/// them in Firestore); the agenda, when there is one, is shown under this
/// card by the detail screen. External links have no open button:
/// `url_launcher` isn't a dependency.
class MeetingInfoCard extends StatelessWidget {
  const MeetingInfoCard({
    super.key,
    required this.meeting,
    required this.projectName,
    required this.organizerName,
  });

  final Meeting meeting;
  final String projectName;
  final String organizerName;

  @override
  Widget build(BuildContext context) {
    final m = meeting;
    final link = m.link;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Row(Icons.schedule, formatMeetingStart(m.startAt)),
            if (projectName.isNotEmpty)
              _Row(Icons.folder_outlined, projectName),
            Padding(
              key: const ValueKey('meeting-organizer-row'),
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  UserAvatar(uid: m.organizerId, name: organizerName, size: 22),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Organized by $organizerName',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
            // In-app meetings have no link to copy: the Join button opens
            // the call.
            if (m.inApp)
              const _Row(Icons.videocam_outlined, 'Video call in ProTrack')
            else if (link != null)
              _LinkRow(link: link),
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}

class _LinkRow extends StatelessWidget {
  const _LinkRow({required this.link});

  final String link;

  Future<void> _copy(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: link));
    messenger.showSnackBar(const SnackBar(content: Text('Link copied')));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Icon(Icons.link, size: 18, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              link,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.secondary,
              ),
            ),
          ),
          TextButton.icon(
            onPressed: () => _copy(context),
            icon: const Icon(Icons.copy, size: 16),
            label: const Text('Copy link'),
          ),
        ],
      ),
    );
  }
}
