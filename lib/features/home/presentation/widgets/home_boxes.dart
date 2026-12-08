import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme.dart';
import '../../../../core/widgets/sticker_image.dart';
import '../../../leave/application/leave_providers.dart';
import '../../../leave/presentation/leave_paths.dart';
import '../../../projects/application/projects_providers.dart';
import '../home_paths.dart';
import 'home_box.dart';

/// Home's Leave banner (both roles): "Apply leave" (the Request Leave form)
/// and, for Admins, "Approve requests" with a live count of the requests
/// waiting for me (hidden at 0), or for Members "My leaves" (balance and
/// my requests). All pushed routes.
class LeaveBanner extends ConsumerWidget {
  const LeaveBanner({super.key, required this.adminView});

  final bool adminView;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final home = Theme.of(context).homeColors;
    final pending = adminView
        ? ref.watch(pendingLeaveForMeProvider).value?.length ?? 0
        : 0;
    return HomeBox(
      key: const ValueKey('home-leave-banner'),
      colors: home.leave,
      sticker: StickerImage(
        HomeStickers.leave,
        fallbackIcon: Icons.beach_access_outlined,
        color: home.leaveAccent,
      ),
      title: 'Leave',
      subtitle: 'Time off, requests and approvals',
      bottom: _LeaveActions(
        apply: FilledButton(
          key: const ValueKey('home-apply-leave'),
          style: homeFilledStyle(home.leave),
          onPressed: () => context.push(applyLeavePath(adminView: adminView)),
          child: const HomeButtonLabel(
            label: 'Apply leave',
            icon: Icons.edit_calendar_outlined,
            singleLine: true,
          ),
        ),
        secondary: adminView
            ? _ApproveButton(pending: pending)
            : OutlinedButton(
                key: const ValueKey('home-my-leaves'),
                style: homeSecondaryStyle(context),
                onPressed: () => context.push(myLeavesPath),
                child: const HomeButtonLabel(
                  label: 'My leaves',
                  icon: Icons.history,
                  singleLine: true,
                ),
              ),
      ),
    );
  }
}

/// The Leave box's two buttons: always side by side in one row at equal
/// width (10 px gap, min height 44), on every phone width and text scale.
/// Their labels stay on one line and shrink slightly when space is tight
/// (`HomeButtonLabel.singleLine`) instead of moving a button.
class _LeaveActions extends StatelessWidget {
  const _LeaveActions({required this.apply, required this.secondary});

  final Widget apply;
  final Widget secondary;

  @override
  Widget build(BuildContext context) {
    return Row(
      key: const ValueKey('home-leave-actions-row'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: apply),
        const SizedBox(width: 10),
        Expanded(child: secondary),
      ],
    );
  }
}

/// "Approve requests" with a small coral count badge on its top-right
/// corner (hidden at 0).
class _ApproveButton extends StatelessWidget {
  const _ApproveButton({required this.pending});

  final int pending;

  @override
  Widget build(BuildContext context) {
    final home = Theme.of(context).homeColors;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            key: const ValueKey('home-approve-requests'),
            style: homeSecondaryStyle(context),
            onPressed: () => context.push(leaveManagementPath),
            child: const HomeButtonLabel(
              label: 'Approve requests',
              icon: Icons.checklist,
              singleLine: true,
            ),
          ),
        ),
        if (pending > 0)
          Positioned(
            top: -6,
            right: -6,
            child: Container(
              key: const ValueKey('home-approve-badge'),
              constraints: const BoxConstraints(minWidth: 20),
              height: 20,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: home.badge,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                pending > 99 ? '99+' : '$pending',
                semanticsLabel: '$pending leave requests to decide',
                style: TextStyle(
                  color: home.onBadge,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Admin only: "Start something new" → the create-project form (replaces
/// the old New Project button).
class CreateProjectBox extends StatelessWidget {
  const CreateProjectBox({super.key});

  @override
  Widget build(BuildContext context) {
    final home = Theme.of(context).homeColors;
    return HomeBox(
      key: const ValueKey('home-create-box'),
      colors: home.create,
      sticker: StickerImage(
        HomeStickers.newProject,
        fallbackIcon: Icons.rocket_launch_outlined,
        color: home.createAccent,
      ),
      title: 'Start something new',
      subtitle: 'Create a project for your team',
      trailingWidth: homeButtonWidth(context, label: 'Create', icon: true),
      trailing: FilledButton(
        key: const ValueKey('home-create-project'),
        style: homeFilledStyle(home.create),
        onPressed: () => context.push('/leader/projects/new'),
        child: const HomeButtonLabel(label: 'Create', icon: Icons.add),
      ),
    );
  }
}

/// The compact "View" button: 16 px of side padding in all (10 left, 6
/// right beside the chevron), so the title gets the room.
const _viewPadding = EdgeInsets.fromLTRB(10, 8, 6, 8);

/// "Completed projects" → the read-only Completed projects screen.
class CompletedProjectsBox extends ConsumerWidget {
  const CompletedProjectsBox({super.key, required this.adminView});

  final bool adminView;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final home = Theme.of(context).homeColors;
    final count = ref.watch(completedRecordCountProvider);
    return HomeBox(
      key: const ValueKey('home-completed-box'),
      colors: home.completed,
      sticker: StickerImage(
        HomeStickers.completedProjects,
        fallbackIcon: Icons.emoji_events_outlined,
        color: home.completedAccent,
      ),
      title: 'Completed projects',
      subtitle: completedBoxSubtitle(count),
      // The short button always stays beside the text (the title wraps to
      // two lines instead when it's tight).
      keepTrailingInline: true,
      trailingWidth: homeButtonWidth(
        context,
        label: 'View',
        trailingIcon: true,
        padding: _viewPadding,
      ),
      trailing: Tooltip(
        message: viewCompletedLabel,
        excludeFromSemantics: true,
        child: FilledButton(
          key: const ValueKey('home-view-record'),
          style: homeFilledStyle(home.completed, padding: _viewPadding),
          onPressed: () =>
              context.push(completedProjectsPath(adminView: adminView)),
          // Screen readers hear the full action, not just "View".
          child: Semantics(
            label: viewCompletedLabel,
            child: const ExcludeSemantics(
              child: HomeButtonLabel(
                label: 'View',
                trailingIcon: Icons.chevron_right,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The Completed box button's tooltip and screen-reader label.
const viewCompletedLabel = 'View completed projects';

/// The Completed box's subtitle, with the number of projects the Completed
/// projects screen lists ([completedRecordCountProvider]).
String completedBoxSubtitle(int count) => switch (count) {
  0 => 'See your finished work',
  1 => '1 project · see your finished work',
  _ => '$count projects · see your finished work',
};
