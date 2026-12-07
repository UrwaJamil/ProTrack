import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/data/app_user.dart';
import '../data/conversation.dart';

/// The Create group draft: the people picked so far (without me) and the
/// name. Step 1 needs at least one person; step 2 a valid name.
class GroupDraft {
  const GroupDraft({this.selected = const [], this.name = ''});

  /// In the order they were picked.
  final List<AppUser> selected;
  final String name;

  /// The creator is added automatically, so at most 29 others.
  static const maxOthers = maxGroupMembers - 1;

  bool isSelected(String uid) => selected.any((u) => u.uid == uid);

  bool get canContinue => selected.isNotEmpty;

  bool get isFull => selected.length >= maxOthers;

  String? get nameError => validateGroupName(name.trim());

  bool get canCreate => canContinue && nameError == null;

  GroupDraft copyWith({List<AppUser>? selected, String? name}) =>
      GroupDraft(selected: selected ?? this.selected, name: name ?? this.name);
}

final groupDraftProvider =
    NotifierProvider.autoDispose<GroupDraftController, GroupDraft>(
      GroupDraftController.new,
    );

class GroupDraftController extends Notifier<GroupDraft> {
  @override
  GroupDraft build() => const GroupDraft();

  /// Adds or removes [user]; adding is ignored once the group is full.
  void toggle(AppUser user) {
    final s = state;
    if (s.isSelected(user.uid)) {
      state = s.copyWith(
        selected: [
          for (final u in s.selected)
            if (u.uid != user.uid) u,
        ],
      );
    } else if (!s.isFull) {
      state = s.copyWith(selected: [...s.selected, user]);
    }
  }

  void setName(String name) => state = state.copyWith(name: name);
}
