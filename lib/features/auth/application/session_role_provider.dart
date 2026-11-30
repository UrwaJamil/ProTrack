import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/app_user.dart';
import 'auth_controller.dart';

/// Whether the signed-in account is an Admin (`users/{uid}.defaultRole ==
/// "leader"`, the field the rules check). Decides which Settings rows and
/// which Monthly leave scope show. False when auth isn't available (never
/// throws). Overridable in tests.
final isAdminSessionProvider = Provider<bool>((ref) {
  try {
    return ref.watch(
          authControllerProvider.select((s) => s.profile?.defaultRole),
        ) ==
        UserRole.leader;
  } catch (_) {
    return false;
  }
});
