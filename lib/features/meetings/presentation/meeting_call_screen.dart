import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/utils/screen_awake.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/application/session_role_provider.dart';
import '../../auth/data/app_user.dart';
import '../../projects/application/projects_providers.dart';
import '../application/meeting_call_providers.dart';
import '../application/meeting_join.dart';
import '../application/meetings_providers.dart';
import '../data/livekit_config.dart';
import '../data/meeting.dart';
import '../data/meeting_repository.dart';
import '../data/meeting_room_controller.dart';
import 'widgets/call_controls.dart';
import 'widgets/call_grid.dart';
import 'widgets/call_lobby.dart';
import 'widgets/call_participants_sheet.dart';

/// The in-app call of a meeting (`/meeting/:mid/call`, both roles, full
/// screen without the bottom nav): a lobby (camera preview, mic / camera,
/// your name), then the call (participant grid, self-view, controls).
/// Only the organizer and the participants get in, and only inside the
/// join window (`meetingJoinStatus`); the token server enforces the same
/// for real. A meeting ended for everyone (`endedAt`) or expired can't be
/// entered ("This meeting has ended"); one that ends while you're inside
/// takes you out ("The host ended this meeting"). Always dark, whatever
/// the app theme.
class MeetingCallScreen extends ConsumerStatefulWidget {
  const MeetingCallScreen({
    super.key,
    required this.meetingId,
    this.autoJoin = false,
    this.openParticipants = false,
  });

  final String meetingId;

  /// Dev preview: skip the lobby / open the participants sheet at once.
  final bool autoJoin;
  final bool openParticipants;

  @override
  ConsumerState<MeetingCallScreen> createState() => _MeetingCallScreenState();
}

class _MeetingCallScreenState extends ConsumerState<MeetingCallScreen> {
  /// Set once the session (lobby / call) was shown: from then on the
  /// session stays mounted and gets every meeting update, so it can react
  /// to `endedAt` itself instead of being swapped for a gate page.
  bool _entered = false;

  String get meetingId => widget.meetingId;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: AppTheme.darkTheme,
      child: Builder(builder: (context) => _body(context, ref)),
    );
  }

  Widget _body(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(currentUidProvider) ?? '';
    final now = ref.watch(meetingClockProvider)();
    final async = ref.watch(meetingProvider(meetingId));

    Widget page(Widget body) => Scaffold(
      appBar: AppBar(title: const Text('Meeting')),
      body: body,
    );

    if (!ref.watch(meetingsConfiguredProvider)) {
      return page(
        const EmptyState(
          icon: Icons.videocam_off_outlined,
          title: meetingsNotConfiguredMessage,
          message: 'Ask the app owner to add the LiveKit settings.',
        ),
      );
    }
    return async.when(
      loading: () => page(const Center(child: CircularProgressIndicator())),
      error: (_, _) => page(
        ErrorState(
          message:
              "We couldn't load this meeting. You may not be invited to it.",
          onRetry: () => ref.invalidate(meetingProvider(meetingId)),
        ),
      ),
      data: (m) {
        if (m == null) {
          return page(
            const EmptyState(
              icon: Icons.search_off,
              title: 'This meeting no longer exists',
              message: 'The organizer may have cancelled it.',
            ),
          );
        }
        if (!_entered) {
          final status = meetingJoinStatus(m, uid, now: now);
          if (status == MeetingJoinStatus.ended) {
            return page(
              EmptyState(
                key: const ValueKey('call-meeting-ended'),
                icon: Icons.event_busy_outlined,
                title: 'This meeting has ended',
                message: m.title,
              ),
            );
          }
          if (!status.isOpen) {
            return page(
              EmptyState(
                icon: Icons.videocam_off_outlined,
                title: "Can't join right now",
                message: status.reason!,
              ),
            );
          }
          _entered = true;
        }
        return _CallSession(
          meeting: m,
          uid: uid,
          autoJoin: widget.autoJoin,
          openParticipants: widget.openParticipants,
        );
      },
    );
  }
}

enum _Phase { lobby, call }

/// Shown (as a SnackBar, after the call screen closes) to everyone still in
/// the call or lobby when the host ends the meeting.
const hostEndedMeetingMessage = 'The host ended this meeting';

/// Shown to the host when "End meeting for everyone" couldn't be saved;
/// they stay in the call.
const endMeetingFailedMessage =
    "We couldn't end the meeting. Check your connection and try again.";

class _CallSession extends ConsumerStatefulWidget {
  const _CallSession({
    required this.meeting,
    required this.uid,
    required this.autoJoin,
    required this.openParticipants,
  });

  final Meeting meeting;
  final String uid;
  final bool autoJoin;
  final bool openParticipants;

  @override
  ConsumerState<_CallSession> createState() => _CallSessionState();
}

class _CallSessionState extends ConsumerState<_CallSession> {
  late final MeetingRoomController _c = ref.read(
    meetingRoomControllerFactoryProvider,
  )();
  late final _name = TextEditingController(
    text: ref.read(authControllerProvider).profile?.name ?? '',
  );
  // Read once: `ref` is not usable in dispose().
  late final ScreenAwake _screenAwake;
  StreamSubscription<CallSignal>? _signals;

  _Phase _phase = _Phase.lobby;
  bool _joining = false;
  String? _lobbyError;
  bool _awake = false;

  /// The host's "End meeting for everyone" is being saved (double taps
  /// are ignored; the leave button is disabled meanwhile).
  bool _ending = false;

  /// Leaving / closing has begun (one way out only).
  bool _closing = false;

  /// The host's pending `markStarted` write: ending waits for it, since
  /// the rules accept `endedAt` only after `startedAt`.
  Future<void>? _starting;

  Meeting get _m => widget.meeting;
  bool get _isHost => _m.isOrganizer(widget.uid);

  @override
  void didUpdateWidget(covariant _CallSession old) {
    super.didUpdateWidget(old);
    // The meeting doc is the source of truth: when `endedAt` appears
    // (the host ended it), everyone else still here leaves. The host who
    // is ending it right now leaves through [_endForEveryone].
    if (old.meeting.endedAt == null &&
        widget.meeting.endedAt != null &&
        !_ending) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _hostEnded());
    }
  }

  @override
  void initState() {
    super.initState();
    _screenAwake = ref.read(screenAwakeProvider);
    _signals = _c.signals.listen(_onSignal);
    if (widget.autoJoin) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _join());
    } else {
      unawaited(_c.setPreviewCamera(true));
    }
  }

  @override
  void dispose() {
    unawaited(_signals?.cancel());
    unawaited(_c.leave());
    _c.dispose();
    _name.dispose();
    if (_awake) unawaited(_screenAwake.disable());
    super.dispose();
  }

  String get _myName {
    final typed = _name.text.trim();
    if (typed.isNotEmpty) return typed;
    return ref.read(authControllerProvider).profile?.name ?? 'The host';
  }

  void _setAwake(bool on) {
    if (_awake == on) return;
    _awake = on;
    unawaited(on ? _screenAwake.enable() : _screenAwake.disable());
  }

  /// Signals count only when the meeting's organizer sent them.
  void _onSignal(CallSignal s) {
    if (s.from != _m.organizerId || _isHost || !mounted) return;
    switch (s.type) {
      // A fast path only: the host sends it after `endedAt` is saved, and
      // the meeting doc listener (didUpdateWidget) does the same.
      case CallSignalType.meetingEnded:
        unawaited(_hostEnded());
      case CallSignalType.muteRequest:
        if (!_c.micEnabled) return;
        unawaited(_c.setMic(false));
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('The host asked you to mute')),
        );
    }
  }

  Future<void> _join() async {
    if (_joining) return;
    setState(() {
      _joining = true;
      _lobbyError = null;
    });
    final profileName =
        ref.read(authControllerProvider).profile?.name ?? 'Guest';
    final name = _name.text.trim().isEmpty ? profileName : _name.text.trim();
    try {
      final token = await ref
          .read(meetingTokenProvider)
          .tokenFor(
            roomName: meetingRoomName(_m),
            identity: widget.uid,
            displayName: name,
          );
      await _c.connect(
        url: ref.read(liveKitConfigProvider).url,
        token: token,
        identity: widget.uid,
        name: name,
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          _joining = false;
          _lobbyError =
              "We couldn't get you into the meeting. Please try again.";
        });
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      _joining = false;
      _phase = _Phase.call;
    });
    if (_c.state == CallConnectionState.connected) _onConnected();
  }

  void _onConnected() {
    _setAwake(true);
    // The host's first join stamps startedAt (once; best effort).
    if (_isHost && _m.startedAt == null && _starting == null) {
      _starting = ref
          .read(meetingRepositoryProvider)
          .markStarted(_m.id, hostName: _myName)
          .catchError((Object _) {});
    }
    if (widget.openParticipants) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showParticipants();
      });
    }
  }

  Future<void> _retry() async {
    setState(() => _phase = _Phase.lobby);
    await _join();
  }

  /// Leaves the room (releasing the camera and mic) and closes the screen.
  /// [message], if any, shows as a SnackBar on the screen underneath.
  Future<void> _leaveAndClose({String? message}) async {
    if (_closing) return;
    _closing = true;
    // Captured now: the app's messenger outlives this route.
    final messenger = ScaffoldMessenger.maybeOf(context);
    final signals = _signals;
    _signals = null;
    unawaited(signals?.cancel());
    _setAwake(false);
    await _c.leave();
    _close();
    if (message != null) {
      messenger?.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  /// The host ended the meeting (`endedAt` arrived, or their signal):
  /// leave and go back, saying why.
  Future<void> _hostEnded() async {
    if (!mounted || _ending) return;
    await _leaveAndClose(message: hostEndedMeetingMessage);
  }

  Future<void> _onLeave() async {
    if (_closing || _ending) return;
    // "Leave" never ends the meeting for the others.
    if (!_isHost) return _leaveAndClose();
    final choice = await showHostLeaveSheet(context);
    if (choice == null || !mounted) return;
    if (choice == HostLeaveChoice.endForAll) return _endForEveryone();
    await _leaveAndClose();
  }

  /// "End meeting for everyone": saves `endedAt` first (everyone's call
  /// screen listens for it), then tells the room, then leaves. If saving
  /// fails the host stays in the call and sees why.
  Future<void> _endForEveryone() async {
    if (_ending || _closing) return;
    setState(() => _ending = true);
    try {
      await _starting;
      await ref.read(meetingRepositoryProvider).endForEveryone(_m.id);
    } catch (e) {
      if (!mounted) return;
      setState(() => _ending = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is MeetingClosedException ? e.toString() : endMeetingFailedMessage,
          ),
        ),
      );
      return;
    }
    try {
      await _c.sendSignal(CallSignalType.meetingEnded);
    } catch (_) {
      // Fine: the others leave when they see endedAt on the meeting.
    }
    await _leaveAndClose();
  }

  void _close() {
    if (!mounted) return;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(
        ref.read(isAdminSessionProvider) ? '/leader/meet' : '/member/meet',
      );
    }
  }

  UserRole? _roleOf(String uid) {
    final project = (ref.read(myProjectsProvider).value ?? const [])
        .where((p) => p.id == _m.projectId)
        .firstOrNull;
    return project?.members[uid];
  }

  void _showParticipants() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => Theme(
        data: AppTheme.darkTheme,
        child: CallParticipantsSheet(
          controller: _c,
          organizerId: _m.organizerId,
          isHost: _isHost,
          roleOf: _roleOf,
          onMuteRequest: (p) {
            unawaited(
              _c.sendSignal(CallSignalType.muteRequest, to: [p.identity]),
            );
            ScaffoldMessenger.of(
              this.context,
            ).showSnackBar(SnackBar(content: Text('Asked ${p.name} to mute')));
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Keep watching the session profile so the lobby name prefill is
    // fresh; the projects list feeds the Admin / Member pills.
    ref.watch(myProjectsProvider);
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) {
        if (_phase == _Phase.call &&
            _c.state == CallConnectionState.connected &&
            !_awake) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && !_awake) _onConnected();
          });
        }
        return switch (_phase) {
          _Phase.lobby => Scaffold(
            appBar: AppBar(title: const Text('Meeting')),
            body: CallLobby(
              controller: _c,
              title: _m.title,
              uid: widget.uid,
              name: _name,
              isHost: _isHost,
              joining: _joining,
              error: _lobbyError ?? _c.error,
              onJoin: _join,
              onCancel: _close,
              hostWaiting: !_isHost && _m.startedAt == null,
            ),
          ),
          _Phase.call => _callView(context),
        };
      },
    );
  }

  Widget _callView(BuildContext context) {
    final theme = Theme.of(context);
    final state = _c.state;
    if (state == CallConnectionState.failed) {
      return Scaffold(
        appBar: AppBar(title: const Text('Meeting')),
        body: ErrorState(
          message: _c.error ?? "We couldn't connect to the meeting.",
          onRetry: _retry,
        ),
      );
    }
    if (state == CallConnectionState.disconnected) {
      return Scaffold(
        appBar: AppBar(title: const Text('Meeting')),
        body: ErrorState(
          message: 'You were disconnected from the meeting.',
          onRetry: _retry,
        ),
      );
    }
    if (state == CallConnectionState.connecting ||
        state == CallConnectionState.idle) {
      return const Scaffold(
        body: Center(
          key: ValueKey('call-connecting'),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Connecting…'),
            ],
          ),
        ),
      );
    }

    final everyone = _c.participants;
    final me = _c.local;
    final others = _c.remotes;
    final tiles = others.isEmpty ? [?me] : others;
    // A participant in before the host: the call waits for them (it
    // doesn't fail); the chip goes once the host is in.
    final hostAway =
        !_isHost && !others.any((p) => p.identity == _m.organizerId);
    final waiting = hostAway
        ? 'Waiting for the host to start'
        : others.isEmpty
        ? 'Waiting for others to join'
        : null;
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            _TopBar(title: _m.title, count: everyone.length),
            if (_ending)
              const Padding(
                key: ValueKey('call-ending'),
                padding: EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: LinearProgressIndicator(),
              ),
            if (state == CallConnectionState.reconnecting)
              Container(
                key: const ValueKey('call-reconnecting'),
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                color: theme.appColors.warning,
                child: const Text(
                  'Reconnecting…',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            if (_c.error case final error?)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text(
                  error,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: LayoutBuilder(
                  builder: (context, box) => Stack(
                    children: [
                      Positioned.fill(
                        child: CallGrid(tiles: tiles, controller: _c),
                      ),
                      if (waiting != null)
                        Positioned(
                          left: 0,
                          right: 0,
                          top: 12,
                          child: Center(
                            child: Chip(
                              key: ValueKey(
                                hostAway
                                    ? 'call-waiting-host'
                                    : 'call-waiting-others',
                              ),
                              label: Text(
                                waiting,
                                style: theme.textTheme.labelLarge,
                              ),
                            ),
                          ),
                        ),
                      if (others.isNotEmpty && me != null)
                        Positioned(
                          right: 8,
                          bottom: 8,
                          child: SelfView(
                            participant: me,
                            controller: _c,
                            portrait: box.maxHeight >= box.maxWidth,
                            maxWidth: box.maxWidth,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
              child: CallControlBar(
                controller: _c,
                participantCount: everyone.length,
                onParticipants: _showParticipants,
                onLeave: _ending ? null : _onLeave,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            Icons.people_outline,
            size: 18,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 4),
          Text(
            '$count',
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
