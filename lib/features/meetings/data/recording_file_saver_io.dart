import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

/// Android / desktop: the app's Downloads folder when the platform has one
/// (on Android: `Android/data/<app>/files/Downloads`, visible in Files
/// app, no storage permission), else the app documents folder.
Future<String> saveRecordingFile(Uint8List bytes, String fileName) async {
  Directory? dir;
  try {
    dir = await getDownloadsDirectory();
  } catch (_) {
    dir = null;
  }
  dir ??= await getApplicationDocumentsDirectory();
  await dir.create(recursive: true);
  final file = File('${dir.path}${Platform.pathSeparator}$fileName');
  await file.writeAsBytes(bytes, flush: true);
  return file.path;
}
