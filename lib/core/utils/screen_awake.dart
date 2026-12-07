import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'screen_awake_web_stub.dart'
    if (dart.library.js_interop) 'screen_awake_web.dart'
    as web;

/// Keeps the screen on during a video call, without a plugin: on Android
/// a method channel to `MainActivity` (`FLAG_KEEP_SCREEN_ON`), on web the
/// Screen Wake Lock API; elsewhere nothing. Failures are ignored (an older
/// browser or a test without the channel just lets the screen sleep).
class ScreenAwake {
  const ScreenAwake();

  static const _channel = MethodChannel('protrack/screen_awake');

  Future<void> enable() => _set(true);

  Future<void> disable() => _set(false);

  Future<void> _set(bool on) async {
    try {
      if (kIsWeb) {
        await web.setWebWakeLock(on);
      } else if (defaultTargetPlatform == TargetPlatform.android) {
        await _channel.invokeMethod<void>('set', on);
      }
    } catch (_) {
      // Not available here: the screen may sleep, the call goes on.
    }
  }
}
