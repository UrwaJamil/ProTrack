import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/date_format.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../auth/application/session_role_provider.dart';
import '../../auth/data/app_user.dart';
import '../../projects/application/projects_providers.dart';
import '../application/leave_providers.dart';
import '../application/monthly_leave.dart';
import '../data/leave_request.dart';
import '../data/leave_type.dart';
import '../data/working_days.dart';
import 'widgets/leave_badges.dart';

const _months = [
  'January', 'February', 'March', 'April', 'May', 'June', //
  'July', 'August', 'September', 'October', 'November', 'December',
];

/// "November 2026".
String monthLabel(DateTime m) => '${_months[m.month - 1]} ${m.year}';

/// Monthly leave (both roles): a month selector, the month's summary
/// (requests, approved / pending / rejected, approved working days), then
/// per person (Admin: the requests they approve) or my own entries
/// (Member). Days follow the app's rule: working days only.
class MonthlyLeaveScreen extends ConsumerWidget {
  const MonthlyLeaveScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdmin = ref.watch(isAdminSessionProvider);
    final month = ref.watch(monthlyLeaveMonthProvider);
    final controller = ref.read(monthlyLeaveMonthProvider.notifier);
    final summary = ref.watch(monthlyLeaveProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Monthly leave')),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            children: [
              _MonthSelector(
                month: month,
                onPrevious: () => controller.shift(-1),
                onNext: () => controller.shift(1),
              ),
              Expanded(
                child: switch (summary) {
                  AsyncValue(:final value?) => _Body(
                    summary: value,
                    isAdmin: isAdmin,
                  ),
                  AsyncValue(hasError: true) => ErrorState(
                    message: "We couldn't load leave.",
                    onRetry: () => ref
                      ..invalidate(myLeaveRequestsProvider)
                      ..invalidate(approverLeaveRequestsProvider),
                  ),
                  _ => const Center(child: CircularProgressIndicator()),
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MonthSelector extends StatelessWidget {
  const _MonthSelector({
    required this.month,
    required this.onPrevious,
    required this.onNext,
  });

  final DateTime month;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Previous month',
            icon: const Icon(Icons.chevron_left),
            onPressed: onPrevious,
          ),
          Expanded(
            child: Text(
              monthLabel(month),
              key: const ValueKey('monthly-leave-month'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          IconButton(
            tooltip: 'Next month',
            icon: const Icon(Icons.chevron_right),
            onPressed: onNext,
          ),
        ],
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.summary, required this.isAdmin});

  final MonthlyLeaveSummary summary;
  final bool isAdmin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final holidays =
        ref.watch(leaveSettingsProvider).value?.holidays ?? const <DateTime>{};
    final uids = [for (final p in summary.people) p.uid];
    final profiles = ref.watch(userProfilesProvider(profilesKey(uids)));
    final names = profiles.value ?? const <String, AppUser>{};
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        _SummaryTiles(summary: summary),
        const SizedBox(height: 20),
        Text(
          isAdmin ? 'People' : 'Your leave this month',
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        if (summary.total == 0)
          const Padding(
            padding: EdgeInsets.only(top: 24),
            child: EmptyState(
              icon: Icons.event_available,
              title: 'No leave this month',
            ),
          )
        else if (isAdmin)
          for (final p in summary.people)
            _PersonRow(
              key: ValueKey('leave-person-${p.uid}'),
              person: p,
              user: names[p.uid],
              onTap: () => _showEntries(
                context,
                name: names[p.uid]?.name ?? 'Unknown user',
                person: p,
                month: summary.month,
                holidays: holidays,
              ),
            )
        else
          for (final p in summary.people)
            for (final r in p.entries)
              _EntryTile(request: r, month: summary.month, holidays: holidays),
      ],
    );
  }

  void _showEntries(
    BuildContext context, {
    required String name,
    required PersonMonthLeave person,
    required DateTime month,
    required Set<DateTime> holidays,
  }) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '$name · ${monthLabel(month)}',
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              for (final r in person.entries)
                _EntryTile(request: r, month: month, holidays: holidays),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryTiles extends StatelessWidget {
  const _SummaryTiles({required this.summary});

  final MonthlyLeaveSummary summary;

  @override
  Widget build(BuildContext context) {
    final tiles = [
      ('Requests', '${summary.total}', 'leave-total'),
      ('Approved', '${summary.approved}', 'leave-approved'),
      ('Pending', '${summary.pending}', 'leave-pending'),
      ('Rejected', '${summary.rejected}', 'leave-rejected'),
      ('Approved days', formatDays(summary.approvedDays), 'leave-days'),
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (label, value, key) in tiles)
          _Tile(key: ValueKey(key), label: label, value: value),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: 108,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _PersonRow extends StatelessWidget {
  const _PersonRow({
    super.key,
    required this.person,
    required this.user,
    required this.onTap,
  });

  final PersonMonthLeave person;
  final AppUser? user;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = user?.name ?? '…';
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            UserAvatar.maybeUser(user, uid: person.uid, name: name, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final s in LeaveStatus.values)
                        if (person.count(s) > 0)
                          _StatusCount(status: s, count: person.count(s)),
                    ],
                  ),
                ],
              ),
            ),
            Text(
              '${formatDays(person.approvedDays)} d',
              key: ValueKey('leave-person-days-${person.uid}'),
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            Icon(
              Icons.chevron_right,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusCount extends StatelessWidget {
  const _StatusCount({required this.status, required this.count});

  final LeaveStatus status;
  final int count;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      LeaveStatusPill(status: status),
      if (count > 1) Text(' ×$count'),
    ],
  );
}

class _EntryTile extends StatelessWidget {
  const _EntryTile({
    required this.request,
    required this.month,
    required this.holidays,
  });

  final LeaveRequest request;
  final DateTime month;
  final Set<DateTime> holidays;

  @override
  Widget build(BuildContext context) {
    final days = daysInMonth(request, month, holidays: holidays);
    return ListTile(
      key: ValueKey('leave-entry-${request.id}'),
      contentPadding: EdgeInsets.zero,
      title: Text(request.type.label),
      subtitle: Text(
        '${formatDateRange(request.fromDate, request.toDate)} · '
        '${workingDaysLabel(days)} this month',
      ),
      trailing: LeaveStatusPill(status: request.status),
    );
  }
}
