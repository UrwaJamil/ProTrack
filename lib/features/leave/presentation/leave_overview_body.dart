import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/responsive.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../core/widgets/sticker_image.dart';
import '../../home/presentation/home_paths.dart';
import '../application/leave_providers.dart';
import '../data/leave_balance.dart';
import '../data/leave_request.dart';
import '../data/leave_type.dart';
import 'leave_paths.dart';
import 'widgets/leave_request_tile.dart';
import 'widgets/leave_stat_tiles.dart';

/// My leaves (`/member/leave`): the colored Used / Remaining / Pending
/// cards, Request Leave, and My requests (or a sticker empty state).
class LeaveOverviewBody extends ConsumerWidget {
  const LeaveOverviewBody({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requests = ref.watch(myLeaveRequestsProvider);
    final balance = ref.watch(myLeaveBalanceProvider);
    if (requests.hasError || balance.hasError) {
      return ErrorState(
        message: "We couldn't load your leave.",
        onRetry: () {
          ref.invalidate(myLeaveRequestsProvider);
          ref.invalidate(leaveSettingsProvider);
        },
      );
    }
    final list = requests.value;
    final b = balance.value;
    if (list == null || b == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final settings = ref.watch(leaveSettingsProvider).value;
    final allowance = settings == null
        ? null
        : LeaveType.values
              .where((t) => t.hasBalance)
              .fold<num>(0, (sum, t) => sum + settings.allowanceFor(t));
    return _Content(requests: list, balance: b, allowance: allowance);
  }
}

class _Content extends StatelessWidget {
  const _Content({
    required this.requests,
    required this.balance,
    required this.allowance,
  });

  final List<LeaveRequest> requests;
  final LeaveBalance balance;
  final num? allowance;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CenteredContent(
      // Clip.none: the card shadows reach past the 16 px gutters.
      child: ListView(
        clipBehavior: Clip.none,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
        children: [
          LeaveStatTiles(balance: balance, allowance: allowance),
          const SizedBox(height: 20),
          const RequestLeaveButton(),
          const SizedBox(height: 28),
          Row(
            children: [
              Expanded(
                child: Text(
                  'My requests',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              LabelPill(
                key: const ValueKey('leave-requests-total'),
                label: '${requests.length} total',
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (requests.isEmpty)
            const _NoRequests()
          else
            for (final (i, r) in requests.indexed) ...[
              if (i > 0) const SizedBox(height: 12),
              LeaveRequestTile(
                request: r,
                onOpen: () => context.push(leaveDetailPath(r.id)),
              ),
            ],
        ],
      ),
    );
  }
}

/// Full width, primary filled, 14 px radius, icon + label (the Home
/// "Apply leave" look).
class RequestLeaveButton extends StatelessWidget {
  const RequestLeaveButton({super.key});

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      key: const ValueKey('leave-request-button'),
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
      onPressed: () => context.push(requestLeavePath),
      icon: const Icon(Icons.edit_calendar_outlined, size: 20),
      label: const Text('Request Leave'),
    );
  }
}

/// The leave sticker (with its pastel fallback), a title and a line.
class _NoRequests extends StatelessWidget {
  const _NoRequests();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      key: const ValueKey('leave-empty'),
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
      child: Column(
        children: [
          StickerImage(
            HomeStickers.leave,
            fallbackIcon: Icons.beach_access_outlined,
            color: theme.homeColors.leaveAccent,
            size: 96,
          ),
          const SizedBox(height: 16),
          Text(
            'No leave requests yet',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Requests you send show up here with their status.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
