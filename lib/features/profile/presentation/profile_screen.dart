import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/application/auth_controller.dart';
import '../../auth/data/app_user.dart';
import '../application/profile_photo.dart';
import 'widgets/edit_name_dialog.dart';
import 'widgets/profile_header.dart';
import 'widgets/profile_photo_sheet.dart';
import 'widgets/settings_list.dart';
import 'widgets/settings_row.dart';

/// Profile tab for both roles: a flat header (photo on the left; name,
/// email and the Admin / Member pill on the right; a pencil to edit the
/// name), then the grouped [SettingsList] (Admin-only rows by role) and
/// Sign out. Skill tags stay in the data but aren't shown here.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  ScaffoldMessengerState get _messenger => ScaffoldMessenger.of(context);

  void _snack(String text, {VoidCallback? onRetry}) {
    _messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          action: onRetry == null
              ? null
              : SnackBarAction(label: 'Retry', onPressed: onRetry),
        ),
      );
  }

  Future<void> _changePhoto(AppUser profile) async {
    final choice = await showProfilePhotoSheet(
      context,
      hasPhoto: profile.photoB64 != null,
    );
    if (choice == null || !mounted) return;
    final controller = ref.read(profilePhotoControllerProvider.notifier);
    _report(
      await switch (choice) {
        ProfilePhotoChoice.gallery => controller.chooseFromGallery(),
        ProfilePhotoChoice.remove => controller.remove(),
      },
    );
  }

  void _report(PhotoOutcome outcome) {
    if (!mounted) return;
    final controller = ref.read(profilePhotoControllerProvider.notifier);
    switch (outcome) {
      case PhotoOutcome.cancelled:
        return;
      case PhotoOutcome.updated:
        _snack('Profile photo updated');
      case PhotoOutcome.removed:
        _snack('Profile photo removed');
      case PhotoOutcome.failed:
        if (controller.canRetry) {
          _snack(
            "Couldn't update your photo.",
            onRetry: () async => _report(await controller.retry()),
          );
        } else {
          _snack("Couldn't use that image. Try another photo.");
        }
    }
  }

  Future<void> _editName(AppUser profile) async {
    final name = await showEditNameDialog(context, profile.name);
    if (name == null || name == profile.name || !mounted) return;
    try {
      await ref.read(authControllerProvider.notifier).updateProfile(name: name);
      _snack('Name updated');
    } catch (e) {
      debugPrint('profile name update failed: $e');
      if (mounted) _snack("Couldn't update your name. Try again.");
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(authControllerProvider).profile;
    if (profile == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final saving = ref.watch(profilePhotoControllerProvider);
    return SingleChildScrollView(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ProfileHeader(
                profile: profile,
                saving: saving,
                onAvatarTap: () => _changePhoto(profile),
                onEditName: () => _editName(profile),
              ),
              const SettingsSectionDivider(),
              // Grouped settings; Admin-only rows by the stored role.
              SettingsList(isAdmin: profile.defaultRole == UserRole.leader),
            ],
          ),
        ),
      ),
    );
  }
}
