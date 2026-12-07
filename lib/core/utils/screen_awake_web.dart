import 'dart:js_interop';

/// `navigator.wakeLock` (Screen Wake Lock API), declared here so no extra
/// package is needed.
@JS('navigator.wakeLock')
external _WakeLock? get _wakeLock;

extension type _WakeLock._(JSObject _) implements JSObject {
  external JSPromise<_WakeLockSentinel> request(JSString type);
}

extension type _WakeLockSentinel._(JSObject _) implements JSObject {
  external JSPromise<JSAny?> release();
}

_WakeLockSentinel? _sentinel;

/// Holds (or releases) a screen wake lock while a call is open.
Future<void> setWebWakeLock(bool on) async {
  if (on) {
    if (_sentinel != null) return;
    final lock = _wakeLock;
    if (lock == null) return;
    _sentinel = await lock.request('screen'.toJS).toDart;
  } else {
    final s = _sentinel;
    _sentinel = null;
    await s?.release().toDart;
  }
}
