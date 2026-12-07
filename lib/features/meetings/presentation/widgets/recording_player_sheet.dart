import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../data/meeting_recording.dart';
import '../../data/recording_player.dart';

/// Opens the player for a downloaded recording ([bytes]) in a bottom sheet:
/// play / pause, seek bar, speed 1x / 1.5x / 2x.
Future<void> showRecordingPlayer(
  BuildContext context, {
  required Uint8List bytes,
  required String title,
  required Duration knownDuration,
  required RecordingPlayer Function() playerFactory,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => RecordingPlayerSheet(
    bytes: bytes,
    title: title,
    knownDuration: knownDuration,
    playerFactory: playerFactory,
  ),
);

class RecordingPlayerSheet extends StatefulWidget {
  const RecordingPlayerSheet({
    super.key,
    required this.bytes,
    required this.title,
    required this.knownDuration,
    required this.playerFactory,
  });

  final Uint8List bytes;
  final String title;
  final Duration knownDuration;
  final RecordingPlayer Function() playerFactory;

  @override
  State<RecordingPlayerSheet> createState() => _RecordingPlayerSheetState();
}

class _RecordingPlayerSheetState extends State<RecordingPlayerSheet> {
  late final RecordingPlayer _player = widget.playerFactory();
  final _subs = <StreamSubscription<Object?>>[];
  var _position = Duration.zero;
  late var _duration = widget.knownDuration;
  var _playing = false;
  var _loaded = false;
  var _failed = false;
  var _speed = 1.0;

  @override
  void initState() {
    super.initState();
    _subs
      ..add(_player.position.listen((p) => _update(() => _position = p)))
      ..add(
        _player.duration.listen((d) {
          if (d > Duration.zero) _update(() => _duration = d);
        }),
      )
      ..add(_player.playing.listen((p) => _update(() => _playing = p)));
    _load();
  }

  void _update(VoidCallback fn) {
    if (mounted) setState(fn);
  }

  Future<void> _load() async {
    try {
      await _player.load(widget.bytes);
      _update(() => _loaded = true);
    } catch (e) {
      debugPrint('recording player load failed: ${e.runtimeType}');
      _update(() => _failed = true);
    }
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _player.dispose();
    super.dispose();
  }

  Future<void> _toggle() => _playing ? _player.pause() : _player.play();

  Future<void> _setSpeed(double speed) async {
    setState(() => _speed = speed);
    await _player.setSpeed(speed);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final maxMs = _duration.inMilliseconds.toDouble();
    final posMs = _position.inMilliseconds
        .clamp(0, _duration.inMilliseconds)
        .toDouble();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            if (_failed)
              Text(
                "This device can't play the recording. Use Download instead.",
                key: const ValueKey('player-failed'),
                style: TextStyle(color: theme.colorScheme.error),
              )
            else ...[
              Slider(
                key: const ValueKey('player-seek'),
                value: maxMs <= 0 ? 0 : posMs,
                max: maxMs <= 0 ? 1 : maxMs,
                onChanged: !_loaded || maxMs <= 0
                    ? null
                    : (v) {
                        final to = Duration(milliseconds: v.round());
                        setState(() => _position = to);
                        _player.seek(to);
                      },
                semanticFormatterCallback: (v) =>
                    formatRecordingDuration(Duration(milliseconds: v.round())),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    Text(
                      formatRecordingDuration(_position),
                      key: const ValueKey('player-position'),
                    ),
                    const Spacer(),
                    Text(formatRecordingDuration(_duration)),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 16,
                runSpacing: 12,
                children: [
                  IconButton.filled(
                    key: const ValueKey('player-toggle'),
                    iconSize: 32,
                    tooltip: _playing ? 'Pause' : 'Play',
                    onPressed: _loaded ? _toggle : null,
                    icon: _loaded
                        ? Icon(_playing ? Icons.pause : Icons.play_arrow)
                        : const SizedBox.square(
                            dimension: 24,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          ),
                  ),
                  SegmentedButton<double>(
                    key: const ValueKey('player-speed'),
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: 1,
                        label: Text('1x'),
                        tooltip: 'Normal speed',
                      ),
                      ButtonSegment(
                        value: 1.5,
                        label: Text('1.5x'),
                        tooltip: '1.5 times speed',
                      ),
                      ButtonSegment(
                        value: 2,
                        label: Text('2x'),
                        tooltip: 'Double speed',
                      ),
                    ],
                    selected: {_speed},
                    onSelectionChanged: (s) => _setSpeed(s.first),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
