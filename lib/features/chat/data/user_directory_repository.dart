import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/data/app_user.dart';
import '../../auth/data/user_repository.dart';

final userDirectoryRepositoryProvider = Provider<UserDirectoryRepository>(
  (ref) => UserDirectoryRepository(ref.watch(firestoreProvider)),
);

/// Page size for the people list; also the rules' cap on `users` list
/// queries (`limit <= 30`).
const directoryPageSize = 30;

/// One page of people, by name. [cursor] is opaque: pass it back to get
/// the next page.
class UserPage {
  const UserPage({
    required this.users,
    required this.hasMore,
    this.cursor,
  });

  final List<AppUser> users;
  final bool hasMore;
  final Object? cursor;
}

/// "mo mem" → "Mo Mem": names are stored capitalized and Firestore ranges
/// are case-sensitive, so the name-prefix query capitalizes each word.
String titleCaseQuery(String q) => q
    .trim()
    .split(RegExp(r'\s+'))
    .where((w) => w.isNotEmpty)
    .map((w) => w[0].toUpperCase() + w.substring(1))
    .join(' ');

/// Read-only directory of every registered user (`users`), for New chat.
/// Separate from `UserRepository` so its fakes stay as they are.
class UserDirectoryRepository {
  UserDirectoryRepository(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _users =>
      _firestore.collection('users');

  /// Everyone, ordered by name, [directoryPageSize] at a time. Firestore's
  /// automatic single-field index serves it.
  Future<UserPage> page({Object? cursor}) async {
    var query = _users.orderBy('name').limit(directoryPageSize);
    if (cursor is DocumentSnapshot) query = query.startAfterDocument(cursor);
    final snap = await query.get();
    return UserPage(
      users: _parse(snap.docs),
      hasMore: snap.docs.length == directoryPageSize,
      cursor: snap.docs.isEmpty ? cursor : snap.docs.last,
    );
  }

  /// People whose name starts with [query] (title-cased, see
  /// [titleCaseQuery]) or whose email starts with it (lower-cased), up to
  /// [directoryPageSize] of each, merged and sorted by name.
  Future<List<AppUser>> search(String query) async {
    final name = titleCaseQuery(query);
    final email = emailLowerFor(query);
    if (name.isEmpty && email.isEmpty) return const [];
    final results = await Future.wait([
      _prefix('name', name),
      _prefix('emailLower', email),
    ]);
    return mergePeople(results.expand((r) => r));
  }

  Future<List<AppUser>> _prefix(String field, String q) async {
    if (q.isEmpty) return const [];
    final snap = await _users
        .orderBy(field)
        .startAt([q])
        .endAt(['$q'])
        .limit(directoryPageSize)
        .get();
    return _parse(snap.docs);
  }

  /// Profiles that don't parse (e.g. a missing role) are skipped.
  List<AppUser> _parse(List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) {
    final users = <AppUser>[];
    for (final doc in docs) {
      try {
        users.add(AppUser.fromMap(doc.id, doc.data()));
      } on FormatException {
        // Not a complete profile; leave it out of the list.
      }
    }
    return users;
  }
}

/// De-duplicated by uid, sorted by name (then email).
List<AppUser> mergePeople(Iterable<AppUser> people) {
  final byId = <String, AppUser>{for (final u in people) u.uid: u};
  return byId.values.toList()..sort(comparePeople);
}

int comparePeople(AppUser a, AppUser b) {
  final byName = a.name.compareTo(b.name);
  return byName != 0 ? byName : a.email.compareTo(b.email);
}
