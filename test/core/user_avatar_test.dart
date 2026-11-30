import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:team_project_manager/app/theme.dart';
import 'package:team_project_manager/core/widgets/user_avatar.dart';
import 'package:team_project_manager/features/auth/data/app_user.dart';
import 'package:team_project_manager/features/auth/data/user_repository.dart';

import '../support/fake_auth.dart';

final _photo = base64Encode(
  img.encodeJpg(img.Image(width: 8, height: 8), quality: 70),
);

AppUser _user(String uid, {String? photo}) => AppUser(
  uid: uid,
  name: 'Mo Member',
  email: '$uid@example.com',
  defaultRole: UserRole.member,
  skillTags: const [],
  createdAt: DateTime(2026),
  photoB64: photo,
);

/// A users repository that always fails (permission / network).
class _BrokenUsers extends FakeUserRepository {
  @override
  Future<Map<String, AppUser>> fetchMany(Iterable<String> uids) =>
      Future.error(StateError('permission-denied'));
}

Future<void> _pump(
  WidgetTester tester,
  Widget avatar, {
  UserRepository? users,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        userRepositoryProvider.overrideWithValue(
          users ?? FakeUserRepository(),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(body: Center(child: avatar)),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder get _photoImage => find.byKey(const ValueKey('avatar-photo'));

void main() {
  setUp(AvatarImageCache.clear);

  testWidgets('.user: the photo when set', (tester) async {
    await _pump(tester, UserAvatar.user(_user('m1', photo: _photo), size: 40));
    expect(_photoImage, findsOneWidget);
    expect(find.text('MM'), findsNothing);
    final image = tester.widget<Image>(_photoImage);
    expect(image.gaplessPlayback, isTrue);
    expect(tester.getSize(find.byType(UserAvatar)), const Size(40, 40));
  });

  testWidgets('.user: initials without a photo (or after removing it)', (
    tester,
  ) async {
    final user = _user('m1', photo: _photo);
    await _pump(tester, UserAvatar.user(user));
    expect(_photoImage, findsOneWidget);
    await _pump(tester, UserAvatar.user(user.copyWith(clearPhoto: true)));
    expect(_photoImage, findsNothing);
    expect(find.text('MM'), findsOneWidget);
  });

  testWidgets('lookup form: finds the photo by uid', (tester) async {
    final users = FakeUserRepository()
      ..docs['m1'] = _user('m1', photo: _photo).toMap();
    await _pump(
      tester,
      const UserAvatar(uid: 'm1', name: 'Mo Member'),
      users: users,
    );
    expect(_photoImage, findsOneWidget);
  });

  testWidgets('lookup form: a missing users doc shows the initials', (
    tester,
  ) async {
    await _pump(tester, const UserAvatar(uid: 'ghost', name: 'Gil Ghost'));
    expect(_photoImage, findsNothing);
    expect(find.text('GG'), findsOneWidget);
  });

  testWidgets('lookup form: an error shows initials, never throws or spins', (
    tester,
  ) async {
    await _pump(
      tester,
      const UserAvatar(uid: 'm1', name: 'Mo Member'),
      users: _BrokenUsers(),
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('MM'), findsOneWidget);
  });

  testWidgets('maybeUser: .user when known, lookup otherwise', (tester) async {
    await _pump(
      tester,
      UserAvatar.maybeUser(
        _user('m1', photo: _photo),
        uid: 'm1',
        name: 'Mo Member',
      ),
    );
    expect(_photoImage, findsOneWidget);
    await _pump(
      tester,
      UserAvatar.maybeUser(null, uid: 'm1', name: 'Mo Member'),
    );
    expect(find.text('MM'), findsOneWidget);
  });
}
