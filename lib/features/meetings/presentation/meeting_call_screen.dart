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
import '../../profile/presentation/settings_paths.dart';
import '../../projects/application/projects_providers.dart';
import '../application/meeting_call_providers.dart';
import '../application/meeting_join.dart';
import '../application/meetings_providers.dart';
import '../data/livekit_config.dart';
import '../data/meeting.dart';
import '../data/meeting_recording_controller.dart';
import '../data/meeting_repository.dart';
import '../data/meeting_room_controller.dart';
import '../data/recorder_client.dart';
import 'widgets/call_controls.dart';
import 'widgets/call_grid.dart';
import 'widgets/call_lobby.dart';
import 'widgets/call_participants_sheet.dart';
import 'widgets/call_recording.dart';

/// The in-app call of a meeting (`/meeting/:mid/call`, both roles, full
/// screen without the bottom nav): a lobby (camera preview, mic / camera,
/// your name), then the call (participant grid, self-view, controls).
/// Only the organizer and the participants get in, and only inside the
/// join window (`meetingJoinStatus`); the token server enforces the same
/// for real. Always dark, whatever the app theme.
///
/// The host also gets a "Record" button, wired to
/// [MeetingRecordingController] (`meetingRecordingControllerFactoryProvider`):
/// it asks first, then has the recorder on the host's laptop record the
/// call's audio. Everyone sees a "Recording" chip with a timer; the host
/// tells the others with 'recording-started' / 'recording-stopped' data
/// messages (topic 'recording'), re-sent to anyone who joins later, and
/// participants get a notice with OK / Leave meeting.
class MeetingCallScreen extends ConsumerWidget {
  const MeetingCallScreen({
    super.key,
    required this.meetingId,
    this.autoJoin = false,
    this.openParticipants = false,
    this.autoRecord = false,
  });

  final String meetingId;

  /// Dev preview: skip the lobby / open the participants sheet at once /
  /// (host) start recording without asking.
  final bool autoJoin;
  final bool openParticipants;
  final bool autoRecord;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
        final status = meetingJoinStatus(m, uid, now: now);
        if (!status.isOpen) {
          return page(
            EmptyState(
              icon: Icons.videocam_off_outlined,
              title: "Can't join right now",
              message: status.reason!,
            ),
          );
        }
        return _CallSession(
          meeting: m,
          uid: uid,
          autoJoin: autoJoin,
          openParticipants: openParticipants,
          autoRecord: autoRecord,
        );
      },
    );
  }
}

enum _Phase { lobby, call, ended }

class _CallSession extends ConsumerStatefulWidget {
  const _CallSession({
    required this.meeting,
    required this.uid,
    required this.autoJoin,
    required this.openParticipants,
    required this.autoRecord,
  });

  final Meeting meeting;
  final String uid;
  final bool autoJoin;
  final bool openParticipants;
  final bool autoRecord;

  @override
  ConsumerState<_CallSession> createState() => _CallSessionState();
}

class _CallSessionState extends ConsumerState<_CallSession> {
  late final MeetingRoomController _c = ref.read(
    meetingRoomControllerFactoryProvider,
  )();
  late final MeetingRecordingController _recording = ref.read(
    meetingRecordingControllerFactoryProvider,
  )();
  late final _name = TextEditingController(
    text: ref.read(authControllerProvider).profile?.name ?? '',
  );
  // Read once: `ref` is not usable in dispose().
  late final ScreenAwake _screenAwake;
  late final DateTime Function() _clock;
  StreamSubscription<CallSignal>? _signals;

  /// Participants: since when the host's recording runs (from their
  /// signal); null = not recording.
  DateTime? _remoteRecordingSince;

  /// Host: who has been told about the running recording.
  final _announced = <String>{};
  String? _banner;
  Timer? _bannerTimer;
  bool _noticeOpen = false;
  _Phase _phase = _Phase.lobby;
  bool _joining = false;
  String? _lobbyError;
  String _endedTitle = 'You left the meeting';
  bool _awake = false;

  Meeting get _m => widget.meeting;
  bool get _isHost => _m.isOrganizer(widget.uid);

  @override
  void initState() {
    super.initState();
    _screenAwake = ref.read(screenAwakeProvider);
    _clock = ref.read(meetingClockProvider);
    _signals = _c.signals.listen(_onSignal);
    _c.addListener(_announceToNewcomers);
    if (widget.autoJoin) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _join());
    } else {
      unawaited(_c.setPreviewCamera(true));
    }
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    _c.removeListener(_announceToNewcomers);
    // Leaving without the leave button (back, app closed): stop too. The
    // recorder also stops by itself once the room is empty for 2 minutes.
    unawaited(
      _recording
          .stop()
          .then<void>((_) {}, onError: (Object _) {})
          .whenComplete(_recording.dispose),
    );
    unawaited(_signals?.cancel());
    unawaited(_c.leave());
    _c.dispose();
    _name.dispose();
    if (_awake) unawaited(_screenAwake.disable());
    super.dispose();
  }

  void _snack(String text, {SnackBarAction? action}) =>
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(text), action: action));

  void _showBanner(String text) {
    _bannerTimer?.cancel();
    setState(() => _banner = text);
    _bannerTimer = Timer(const Duration(seconds: 6), _hideBanner);
  }

  void _hideBanner() {
    _bannerTimer?.cancel();
    if (mounted && _banner != null) setState(() => _banner = null);
  }

  String get _myName {
    final typed = _name.text.trim();
    if (typed.isNotEmpty) return typed;
    return ref.read(authControllerProvider).profile?.name ?? 'The host';
  }

  /// Host: the Record button. Not set up -> explains; recording -> stops;
  /// else asks, then starts.
  Future<void> _onRecord() async {
    final rec = _recording;
    if (rec.isBusy) return;
    if (!rec.isAvailable) {
      await showRecordingNotSetUp(context);
      return;
    }
    if (rec.isRecording) {
      final messenger = ScaffoldMessenger.of(context);
      final router = GoRouter.of(context);
      if (await _stopRecording()) _showSaved(messenger, router);
      return;
    }
    if (!await confirmStartRecording(context) || !mounted) return;
    await _startRecording();
  }

  Future<void> _startRecording() async {
    try {
      await _recording.start(meetingId: _m.id);
    } on RecorderException catch (e) {
      if (!mounted) return;
      if (e.kind == RecorderErrorKind.notConfigured) {
        await showRecordingNotSetUp(context);
        return;
      }
      _snack(
        e.message,
        action: SnackBarAction(label: 'Retry', onPressed: _startRecording),
      );
      return;
    }
    if (!mounted) return;
    _announced.clear();
    _announceRecording();
    _showBanner('Recording started. Everyone in the call was notified.');
  }

  /// Tells [to] (default: everyone) that the recording runs, with how long.
  void _announceRecording({List<String>? to}) {
    final since = _recording.startedAt ?? _clock();
    final elapsed = _clock().difference(since).inSeconds;
    _announced.addAll(to ?? [for (final p in _c.remotes) p.identity]);
    unawaited(
      _c
          .sendSignal(
            CallSignalType.recordingStarted,
            to: to,
            data: {'by': _myName, 'elapsedSec': elapsed < 0 ? 0 : elapsed},
          )
          .catchError((Object _) {}),
    );
  }

  /// Host, while recording: people who joined since get the signal too.
  void _announceToNewcomers() {
    if (!_isHost || !_recording.isRecording) return;
    final fresh = [
      for (final p in _c.remotes)
        if (!_announced.contains(p.identity)) p.identity,
    ];
    if (fresh.isNotEmpty) _announceRecording(to: fresh);
  }

  /// Stops the recording and tells everyone; false if the recorder
  /// couldn't be reached (the recording then keeps running there).
  Future<bool> _stopRecording() async {
    if (!_recording.isRecording && !_recording.isBusy) return false;
    try {
      await _recording.stop();
    } on RecorderException catch (e) {
      if (mounted) {
        _snack(
          e.message,
          action: SnackBarAction(label: 'Retry', onPressed: () => _onRecord()),
        );
      }
      return false;
    }
    _announced.clear();
    unawaited(
      _c.sendSignal(CallSignalType.recordingStopped).catchError((Object _) {}),
    );
    if (mounted && _phase == _Phase.call) _showBanner('Recording stopped.');
    return true;
  }

  /// "Recording saved to Meeting records" with Open (works after the call
  /// screen closed: [messenger] / [router] are captured first).
  void _showSaved(ScaffoldMessengerState messenger, GoRouter router) {
    final path = meetingRecordPath(_m.id);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          key: const ValueKey('recording-saved'),
          content: const Text('Recording saved to Meeting records'),
          action: SnackBarAction(
            label: 'Open',
            onPressed: () => router.push(path),
          ),
        ),
      );
  }

  /// A participant's notice (once at a time); "Leave meeting" leaves.
  Future<void> _showRecordingNotice(String hostName) async {
    if (_noticeOpen) return;
    _noticeOpen = true;
    final leave = await showRecordingStartedDialog(context, hostName: hostName);
    _noticeOpen = false;
    if (leave && mounted && _phase == _Phase.call) await _onLeave();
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
      case CallSignalType.recordingStarted:
        final elapsed = s.data['elapsedSec'];
        final by = s.data['by'];
        final wasRecording = _remoteRecordingSince != null;
        setState(
          () => _remoteRecordingSince = _clock().subtract(
            Duration(
              seconds: elapsed is num ? elapsed.toInt().clamp(0, 86400) : 0,
            ),
          ),
        );
        if (!wasRecording) {
          _showBanner('This meeting is being recorded.');
          unawaited(
            _showRecordingNotice(
              by is String && by.trim().isNotEmpty ? by.trim() : 'The host',
            ),
          );
        }
      case CallSignalType.recordingStopped:
        if (_remoteRecordingSince == null) return;
        setState(() => _remoteRecordingSince = null);
        _showBanner('The host stopped recording.');
      case CallSignalType.meetingEnded:
        unawaited(_finish('The host ended the meeting'));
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
    if (_isHost && _m.startedAt == null) {
      unawaited(
        ref
            .read(meetingRepositoryProvider)
            .markStarted(_m.id)
            .catchError((Object _) {}),
      );
    }
    if (widget.openParticipants) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showParticipants();
      });
    }
    if (widget.autoRecord && _isHost && !_recording.isRecording) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_startRecording());
      });
    }
  }

  Future<void> _retry() async {
    setState(() => _phase = _Phase.lobby);
    await _join();
  }

  /// Shows the "ended" page at once, then leaves the room (releasing the
  /// camera and mic).
  Future<void> _finish(String title) async {
    _setAwake(false);
    if (mounted) {
      setState(() {
        _endedTitle = title;
        _phase = _Phase.ended;
      });
    }
    final signals = _signals;
    _signals = null;
    unawaited(signals?.cancel());
    await _c.leave();
  }

  Future<void> _onLeave() async {
    if (!_isHost) {
      await _c.leave();
      _setAwake(false);
      _close();
      return;
    }
    final choice = await showHostLeaveSheet(context);
    if (choice == null || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    var saved = false;
    if (_recording.isRecording || _recording.isBusy) {
      // Ending for everyone stops it anyway; just leaving asks first.
      if (choice == HostLeaveChoice.leave &&
          (!await confirmStopAndLeave(context) || !mounted)) {
        return;
      }
      saved = await _stopRecording();
    }
    if (choice == HostLeaveChoice.endForAll) {
      try {
        await _c.sendSignal(CallSignalType.meetingEnded);
      } catch (_) {
        // Leaving anyway; the others still see the host leave.
      }
    }
    await _c.leave();
    _setAwake(false);
    _close();
    if (saved) _showSaved(messenger, router);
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
      listenable: Listenable.merge([_c, _recording]),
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
            ),
          ),
          _Phase.call => _callView(context),
          _Phase.ended => Scaffold(
            body: SafeArea(
              child: EmptyState(
                icon: Icons.call_end,
                title: _endedTitle,
                message: _m.title,
                action: FilledButton(
                  key: const ValueKey('call-close'),
                  onPressed: _close,
                  child: const Text('Close'),
                ),
              ),
            ),
          ),
        };
      },
    );
  }

  /// The chip's start: the host's own recording, or the host's signal.
  DateTime? get _recordingSince => _isHost
      ? (_recording.isRecording ? _recording.startedAt : null)
      : _remoteRecordingSince;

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
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            _TopBar(title: _m.title, count: everyone.length),
            if (_recordingSince case final since?)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: RecordingChip(since: since, clock: _clock),
                ),
              ),
            if (_banner case final banner?)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                child: CallBanner(text: banner, onClose: _hideBanner),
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
                      if (others.isEmpty)
                        Positioned(
                          left: 0,
                          right: 0,
                          top: 12,
                          child: Center(
                            child: Chip(
                              label: Text(
                                'Waiting for others to join',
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
                onLeave: _onLeave,
                onRecord: _isHost ? _onRecord : null,
                recording: _recording.isRecording,
                recordingBusy: _recording.isBusy,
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
