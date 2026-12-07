import 'dart:typed_data';

import 'recording_file_saver_io.dart'
    if (dart.library.js_interop) 'recording_file_saver_web.dart'
    as impl;

/// Saves a downloaded recording for the user: on Android into the app's
/// Downloads (or documents) folder, on web as a browser download. Behind an
/// interface so tests use a fake.
abstract class RecordingFileSaver {
  const RecordingFileSaver();

  /// Saves [bytes] as [fileName]; returns where it went, for the SnackBar
  /// ("Saved to …").
  Future<String> save(Uint8List bytes, String fileName);
}

class PlatformRecordingFileSaver extends RecordingFileSaver {
  const PlatformRecordingFileSaver();

  @override
  Future<String> save(Uint8List bytes, String fileName) =>
      impl.saveRecordingFile(bytes, fileName);
}
