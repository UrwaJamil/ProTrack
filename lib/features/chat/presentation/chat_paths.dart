/// Chat routes on both dashboards (`/leader/chat...`, `/member/chat...`).
String chatsPath({required bool adminView}) =>
    adminView ? '/leader/chat' : '/member/chat';

String newChatPath({required bool adminView}) =>
    '${chatsPath(adminView: adminView)}/new';

/// The conversation with [otherUid] (it may not exist yet).
String conversationPath(String otherUid, {required bool adminView}) =>
    '${chatsPath(adminView: adminView)}/$otherUid';

/// Create group: Admin dashboard only (rules: Admins only).
const newGroupPath = '/leader/chat/new-group';

/// A group conversation and its (read-only) members list.
String groupPath(String cid, {required bool adminView}) =>
    '${chatsPath(adminView: adminView)}/g/$cid';

String groupMembersPath(String cid, {required bool adminView}) =>
    '${groupPath(cid, adminView: adminView)}/members';
