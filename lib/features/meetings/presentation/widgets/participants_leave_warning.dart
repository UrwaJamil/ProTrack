import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme.dart';
import '../../../leave/application/leave_providers.dart';
import '../../../projects/application/projects_providers.dart';
import '../../application/meeting_leave_warnings.dart';

/// Soft warning under the participants: "Ayesha Noor is on leave on this
/// day", from the existing approved-leave data. Never blocks scheduling;
/// shows nothing while that data loads or if it fails.
class ParticipantsLeaveWarning extends ConsumerWidget {
  const ParticipantsLeaveWarning({
    super.key,
    required this.ids,
    required this.day,
  });

  final List<String> ids;
  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final leave = ref.watch(currentLeaveProvider).value ?? const [];
    final away = participantsOnLeave(ids, leave, day);
    if (away.isEmpty) return const SizedBox.shrink();
    final profiles =
        ref.watch(userProfilesProvider(profilesKey(away))).value ?? const {};
    final message = onLeaveWarning([
      for (final id in away) profiles[id]?.name ?? 'Someone',
    ])!;
    final theme = Theme.of(context);
    final color = theme.appColors.warning;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.beach_access_outlined, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
