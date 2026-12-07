import 'package:flutter/material.dart';

import '../../../../core/responsive.dart';
import '../../../../core/widgets/role_pill.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../auth/data/app_user.dart';

/// Profile header (both roles), flat on the page: the large avatar on the
/// left with a camera badge (tap → photo options), name / email / the
/// Admin or Member pill stacked on its right, and a pencil at the far
/// right to edit the name. While [saving] a photo the avatar shows a
/// progress ring and can't be tapped.
class ProfileHeader extends StatelessWidget {
  const ProfileHeader({
    super.key,
    required this.profile,
    required this.saving,
    required this.onAvatarTap,
    required this.onEditName,
  });

  static const avatarSize = 88.0;

  final AppUser profile;
  final bool saving;
  final VoidCallback onAvatarTap;
  final VoidCallback onEditName;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    // Narrow phones: a smaller avatar, so name, email and pencil fit.
    final avatar = layoutSizeOf(context).isCompact ? 72.0 : avatarSize;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 4, 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Semantics(
            button: true,
            label: 'Change profile photo',
            child: InkWell(
              key: const ValueKey('profile-avatar'),
              customBorder: const CircleBorder(),
              onTap: saving ? null : onAvatarTap,
              child: SizedBox.square(
                dimension: avatar,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    UserAvatar.user(profile, size: avatar),
                    if (saving)
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: colors.surface.withValues(alpha: 0.6),
                          ),
                          child: const Center(
                            child: CircularProgressIndicator(),
                          ),
                        ),
                      ),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: colors.primary,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: theme.scaffoldBackgroundColor,
                            width: 2,
                          ),
                        ),
                        child: Icon(
                          Icons.photo_camera,
                          size: 15,
                          color: colors.onPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.name.isEmpty ? 'No name' : profile.name,
                  key: const ValueKey('profile-name'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  profile.email,
                  key: const ValueKey('profile-email'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                RolePill(role: profile.defaultRole),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Edit name',
            icon: const Icon(Icons.edit_outlined),
            onPressed: onEditName,
          ),
        ],
      ),
    );
  }
}
