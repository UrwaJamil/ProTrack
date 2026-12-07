import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/role_pill.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../auth/data/app_user.dart';
import '../../projects/application/projects_providers.dart';
import '../application/group_draft_controller.dart';
import '../application/new_chat_controller.dart';
import '../data/chat_repository.dart';
import '../data/conversation.dart';
import 'chat_paths.dart';

/// Create group (Admin only; the rules refuse anyone else): step 1 picks
/// members (the same paged list / search as New chat, without me — I'm
/// added automatically; at least one, at most 29), step 2 names the group
/// (1–50) and creates it, empty, then opens it.
class CreateGroupScreen extends ConsumerStatefulWidget {
  const CreateGroupScreen({super.key});

  @override
  ConsumerState<CreateGroupScreen> createState() => _CreateGroupScreenState();
}

class _CreateGroupScreenState extends ConsumerState<CreateGroupScreen> {
  var _naming = false;
  var _creating = false;

  Future<void> _create() async {
    final me = ref.read(currentUidProvider);
    final draft = ref.read(groupDraftProvider);
    if (me == null || !draft.canCreate) return;
    setState(() => _creating = true);
    try {
      final cid = await ref
          .read(chatRepositoryProvider)
          .createGroup(
            me: me,
            name: draft.name.trim(),
            others: [for (final u in draft.selected) u.uid],
          );
      if (mounted) context.pushReplacement(groupPath(cid, adminView: true));
    } catch (e) {
      debugPrint('chat create group failed: $e');
      if (mounted) {
        setState(() => _creating = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Couldn't create the group. Try again."),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(groupDraftProvider);
    return PopScope(
      // Back from naming returns to the picker, keeping the selection.
      canPop: !_naming,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _naming) setState(() => _naming = false);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_naming ? 'New group' : 'Add members'),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(20),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                '${draft.selected.length} of ${GroupDraft.maxOthers} selected',
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ),
          ),
        ),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: _naming
                ? _NameStep(creating: _creating, onCreate: _create)
                : _PickStep(onNext: () => setState(() => _naming = true)),
          ),
        ),
      ),
    );
  }
}

/// The picked people as removable chips.
class _SelectedChips extends ConsumerWidget {
  const _SelectedChips();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(groupDraftProvider);
    if (draft.selected.isEmpty) return const SizedBox.shrink();
    final controller = ref.read(groupDraftProvider.notifier);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final u in draft.selected)
            InputChip(
              key: ValueKey('selected-${u.uid}'),
              avatar: UserAvatar.user(u, size: 24),
              label: Text(u.name),
              onDeleted: () => controller.toggle(u),
            ),
        ],
      ),
    );
  }
}

class _PickStep extends ConsumerWidget {
  const _PickStep({required this.onNext});

  final VoidCallback onNext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(groupPickerControllerProvider);
    final picker = ref.read(groupPickerControllerProvider.notifier);
    final draft = ref.watch(groupDraftProvider);
    final people = state.rows;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: TextField(
            onChanged: picker.setQuery,
            textInputAction: TextInputAction.search,
            decoration: const InputDecoration(
              hintText: 'Search by name or email',
              prefixIcon: Icon(Icons.search),
            ),
          ),
        ),
        const _SelectedChips(),
        Expanded(
          child: people.isEmpty
              ? state.loading
                    ? const Center(child: CircularProgressIndicator())
                    : state.error
                    ? ErrorState(
                        message: "We couldn't load people.",
                        onRetry: picker.retry,
                      )
                    : const EmptyState(
                        icon: Icons.person_search_outlined,
                        title: 'No people found',
                      )
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 16),
                  itemCount: people.length + (state.hasMore ? 1 : 0),
                  itemBuilder: (context, i) {
                    if (i == people.length) {
                      // Built near the end: load the next page.
                      if (!state.loading && !state.error) {
                        WidgetsBinding.instance.addPostFrameCallback(
                          (_) => picker.loadMore(),
                        );
                      }
                      return const Padding(
                        padding: EdgeInsets.all(12),
                        child: Center(
                          child: SizedBox.square(
                            dimension: 24,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                      );
                    }
                    final u = people[i];
                    return _PersonCheckRow(
                      key: ValueKey('pick-${u.uid}'),
                      user: u,
                      selected: draft.isSelected(u.uid),
                      enabled: draft.isSelected(u.uid) || !draft.isFull,
                      onToggle: () =>
                          ref.read(groupDraftProvider.notifier).toggle(u),
                    );
                  },
                ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: PrimaryButton(
              label: 'Next',
              onPressed: draft.canContinue ? onNext : null,
            ),
          ),
        ),
      ],
    );
  }
}

class _PersonCheckRow extends StatelessWidget {
  const _PersonCheckRow({
    super.key,
    required this.user,
    required this.selected,
    required this.enabled,
    required this.onToggle,
  });

  final AppUser user;
  final bool selected;
  final bool enabled;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      enabled: enabled,
      onTap: onToggle,
      leading: UserAvatar.user(user, size: 40),
      title: Text(
        user.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(user.email, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          RolePill(role: user.defaultRole),
          Checkbox(
            value: selected,
            onChanged: enabled ? (_) => onToggle() : null,
          ),
        ],
      ),
    );
  }
}

class _NameStep extends ConsumerWidget {
  const _NameStep({required this.creating, required this.onCreate});

  final bool creating;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(groupDraftProvider);
    final error = draft.name.isEmpty ? null : draft.nameError;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        TextField(
          key: const ValueKey('group-name'),
          autofocus: true,
          maxLength: maxGroupNameLength,
          textCapitalization: TextCapitalization.words,
          onChanged: ref.read(groupDraftProvider.notifier).setName,
          decoration: InputDecoration(
            labelText: 'Group name',
            hintText: 'e.g. Design Team',
            prefixIcon: const Icon(Icons.groups_outlined),
            errorText: error,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Members: you + ${draft.selected.length}',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const _SelectedChips(),
        const SizedBox(height: 16),
        PrimaryButton(
          label: 'Create',
          busy: creating,
          onPressed: draft.canCreate ? onCreate : null,
        ),
      ],
    );
  }
}
