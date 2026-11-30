import 'package:flutter/material.dart';

enum ProfilePhotoChoice { gallery, remove }

/// "Choose from gallery" / "Remove photo" (the latter only with a photo).
Future<ProfilePhotoChoice?> showProfilePhotoSheet(
  BuildContext context, {
  required bool hasPhoto,
}) => showModalBottomSheet<ProfilePhotoChoice>(
  context: context,
  showDragHandle: true,
  builder: (context) {
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Choose from gallery'),
            onTap: () => Navigator.pop(context, ProfilePhotoChoice.gallery),
          ),
          if (hasPhoto)
            ListTile(
              leading: Icon(Icons.delete_outline, color: colors.error),
              title: Text(
                'Remove photo',
                style: TextStyle(color: colors.error),
              ),
              onTap: () => Navigator.pop(context, ProfilePhotoChoice.remove),
            ),
          const SizedBox(height: 8),
        ],
      ),
    );
  },
);
