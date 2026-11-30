import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/user_repository.dart';
import 'auth_controller.dart';

/// How long a photo lookup may take before the avatar keeps its initials.
const photoLookupTimeout = Duration(seconds: 15);

/// A person's profile photo (`users/{uid}.photoB64`), or null (initials).
///
/// For me it follows the session profile, so an upload / removal shows at
/// once. For anyone else it reads `users/{uid}` once per session (kept
/// alive; no automatic retry). It never throws and never stays loading:
/// a missing doc, a permission error or a timeout is simply null.
final userPhotoProvider = FutureProvider.family<String?, String>((
  ref,
  uid,
) async {
  // My own photo: '' when I have none, null when uid isn't me (or auth
  // isn't available).
  String? mine;
  try {
    mine = ref.watch(
      authControllerProvider.select(
        (s) => s.profile?.uid == uid ? (s.profile?.photoB64 ?? '') : null,
      ),
    );
  } catch (_) {
    mine = null;
  }
  if (mine != null) return mine.isEmpty ? null : mine;
  try {
    // fetchMany (not fetch): a plain read, without fetch's back-fill
    // write, which the rules would refuse for someone else's doc.
    final users = await ref
        .read(userRepositoryProvider)
        .fetchMany([uid])
        .timeout(photoLookupTimeout);
    return users[uid]?.photoB64;
  } catch (_) {
    return null;
  }
}, retry: (_, _) => null);
