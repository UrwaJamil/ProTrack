import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:team_project_manager/app/theme.dart';
import 'package:team_project_manager/core/widgets/role_pill.dart';
import 'package:team_project_manager/core/widgets/user_avatar.dart';
import 'package:team_project_manager/features/auth/data/app_user.dart';
import 'package:team_project_manager/features/notifications/application/notification_providers.dart';
import 'package:team_project_manager/features/profile/application/profile_photo.dart';
import 'package:team_project_manager/features/profile/presentation/profile_screen.dart';
import 'package:team_project_manager/navigation/protrack_app_bar.dart';

import '../support/fake_auth.dart';

/// What the fake gallery returns: a 400×300 JPEG.
Uint8List _picked() =>
    img.encodeJpg(img.Image(width: 400, height: 300), quality: 90);

typedef _Fakes = ({FakeUserRepository users, List<String> picks});

Future<_Fakes> _pump(
  WidgetTester tester, {
  UserRole role = UserRole.leader,
  bool cancelPick = false,
  ProcessPhoto? processor,
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(390, 884);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  AvatarImageCache.clear();
  final auth = FakeAuthRepository();
  final users = FakeUserRepository();
  users.docs['me'] = AppUser(
    uid: 'me',
    name: 'Ada Admin',
    email: 'ada@example.com',
    defaultRole: role,
    skillTags: const ['Flutter', 'Firebase'],
    createdAt: DateTime(2026),
  ).toMap();
  final picks = <String>[];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...fakeAuthOverrides(auth: auth, users: users),
        unreadNotificationCountProvider.overrideWithValue(0),
        profilePhotoPickerProvider.overrideWithValue(() async {
          picks.add('pick');
          return cancelPick ? null : _picked();
        }),
        // Inline (no isolate) in widget tests.
        profilePhotoProcessorProvider.overrideWithValue(
          processor ?? (bytes) async => processProfilePhoto(bytes),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: const Scaffold(
          appBar: ProTrackAppBar(profileLocation: '/leader/profile'),
          body: ProfileScreen(),
        ),
      ),
    ),
  );
  auth.restoreSession('me');
  await tester.pumpAndSettle();
  return (users: users, picks: picks);
}

Finder get _appBarPhoto => find.descendant(
  of: find.byType(ProTrackAppBar),
  matching: find.byKey(const ValueKey('avatar-photo')),
);

Finder get _headerPhoto => find.descendant(
  of: find.byKey(const ValueKey('profile-avatar')),
  matching: find.byKey(const ValueKey('avatar-photo')),
);

Future<void> _choose(WidgetTester tester, String option) async {
  await tester.tap(find.byKey(const ValueKey('profile-avatar')));
  await tester.pumpAndSettle();
  await tester.tap(find.text(option));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'header: avatar left; name, email, pill right; pencil far right',
    (tester) async {
      await _pump(tester);
      final avatar = tester.getRect(
        find.byKey(const ValueKey('profile-avatar')),
      );
      final name = tester.getRect(find.byKey(const ValueKey('profile-name')));
      final email = tester.getRect(find.byKey(const ValueKey('profile-email')));
      final pill = tester.getRect(find.byType(RolePill));
      final pencil = tester.getRect(find.byTooltip('Edit name'));
      expect(avatar.width, 88);
      expect(name.left, greaterThan(avatar.right));
      expect(email.left, greaterThan(avatar.right));
      expect(pill.left, greaterThan(avatar.right));
      expect(name.top, lessThan(email.top));
      expect(email.top, lessThan(pill.top));
      expect(pencil.left, greaterThan(name.right));
      expect(find.text('Ada Admin'), findsWidgets);
      expect(find.text('ada@example.com'), findsOneWidget);
      expect(find.byIcon(Icons.photo_camera), findsOneWidget);
    },
  );

  testWidgets('no skill tags, no Save, no Name / Email / Role fields', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.textContaining('Skill'), findsNothing);
    expect(find.text('Flutter'), findsNothing);
    expect(find.text('Save'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Default role'), findsNothing);
    expect(find.widgetWithText(InputDecorator, 'Email'), findsNothing);
    // The settings list below (Admin rows).
    expect(find.text('Appearance'), findsOneWidget);
    expect(find.text('Team members'), findsOneWidget);
    expect(find.text('Analytics & reports'), findsOneWidget);
    expect(find.text('Sign out'), findsOneWidget);
  });

  testWidgets('role pill: Admin for leader, Member for member', (tester) async {
    await _pump(tester);
    expect(
      find.descendant(of: find.byType(RolePill), matching: find.text('Admin')),
      findsOneWidget,
    );
    await _pump(tester, role: UserRole.member);
    expect(
      find.descendant(of: find.byType(RolePill), matching: find.text('Member')),
      findsOneWidget,
    );
    expect(find.text('Team members'), findsNothing);
  });

  testWidgets('pencil: empty name refused; Save updates the header', (
    tester,
  ) async {
    final fakes = await _pump(tester);
    await tester.tap(find.byTooltip('Edit name'));
    await tester.pumpAndSettle();
    final field = find.byKey(const ValueKey('edit-name-field'));
    await tester.enterText(field, '   ');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your name'), findsOneWidget);
    await tester.enterText(field, '  Ada Lovelace ');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Ada Lovelace'), findsOneWidget);
    expect(fakes.users.docs['me']!['name'], 'Ada Lovelace');
    expect(find.text('Name updated'), findsOneWidget);
  });

  testWidgets('upload: the app bar avatar changes at once; remove → initials', (
    tester,
  ) async {
    final fakes = await _pump(tester);
    expect(_appBarPhoto, findsNothing);
    expect(_headerPhoto, findsNothing);
    // No photo yet: only "Choose from gallery".
    await tester.tap(find.byKey(const ValueKey('profile-avatar')));
    await tester.pumpAndSettle();
    expect(find.text('Remove photo'), findsNothing);
    await tester.tap(find.text('Choose from gallery'));
    await tester.pumpAndSettle();

    expect(fakes.picks, ['pick']);
    expect(fakes.users.photoCalls, ['set:me']);
    final stored = fakes.users.docs['me']!['photoB64'] as String;
    expect(stored, startsWith('/9j/'));
    expect(stored.length, lessThanOrEqualTo(maxPhotoB64Length));
    expect(find.text('Profile photo updated'), findsOneWidget);
    expect(_appBarPhoto, findsOneWidget);
    expect(_headerPhoto, findsOneWidget);

    await _choose(tester, 'Remove photo');
    expect(fakes.users.photoCalls, ['set:me', 'remove:me']);
    expect(fakes.users.docs['me']!.containsKey('photoB64'), isFalse);
    expect(find.text('Profile photo removed'), findsOneWidget);
    expect(_appBarPhoto, findsNothing);
    expect(_headerPhoto, findsNothing);
  });

  testWidgets('saving: progress on the avatar, which is disabled', (
    tester,
  ) async {
    // Hold the processing step open to observe the saving state.
    final hold = Completer<void>();
    final fakes = await _pump(
      tester,
      processor: (bytes) async {
        await hold.future;
        return processProfilePhoto(bytes);
      },
    );
    await tester.tap(find.byKey(const ValueKey('profile-avatar')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose from gallery'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('profile-avatar')),
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );
    expect(
      tester
          .widget<InkWell>(find.byKey(const ValueKey('profile-avatar')))
          .onTap,
      isNull,
    );
    hold.complete();
    await tester.pumpAndSettle();
    expect(fakes.users.photoCalls, ['set:me']);
    expect(
      tester
          .widget<InkWell>(find.byKey(const ValueKey('profile-avatar')))
          .onTap,
      isNotNull,
    );
  });

  testWidgets('an upload error shows Retry; Retry succeeds', (tester) async {
    final fakes = await _pump(tester);
    fakes.users.photoError = StateError('offline');
    await _choose(tester, 'Choose from gallery');
    expect(find.text("Couldn't update your photo."), findsOneWidget);
    expect(_appBarPhoto, findsNothing);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(fakes.users.photoCalls, ['set:me']);
    expect(find.text('Profile photo updated'), findsOneWidget);
    expect(_appBarPhoto, findsOneWidget);
    // The same picked image was reused, not picked again.
    expect(fakes.picks, ['pick']);
  });

  testWidgets('cancelling the gallery writes nothing', (tester) async {
    final fakes = await _pump(tester, cancelPick: true);
    await _choose(tester, 'Choose from gallery');
    expect(fakes.picks, ['pick']);
    expect(fakes.users.photoCalls, isEmpty);
    expect(find.byType(SnackBar), findsNothing);
  });
}
