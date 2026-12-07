import 'dart:js_interop';
import 'dart:typed_data';

@JS('Blob')
extension type _Blob._(JSObject _) implements JSObject {
  external factory _Blob(JSArray<JSAny> parts, _BlobOptions options);
}

extension type _BlobOptions._(JSObject _) implements JSObject {
  external factory _BlobOptions({String type});
}

@JS('URL.createObjectURL')
external String _createObjectUrl(_Blob blob);

@JS('URL.revokeObjectURL')
external void _revokeObjectUrl(String url);

@JS('document.createElement')
external _Anchor _createElement(String tag);

extension type _Anchor._(JSObject _) implements JSObject {
  external set href(String value);
  external set download(String value);
  external void click();
}

/// Web: hands the bytes to the browser as a file download.
Future<String> saveRecordingFile(Uint8List bytes, String fileName) async {
  final blob = _Blob([bytes.toJS].toJS, _BlobOptions(type: 'audio/ogg'));
  final url = _createObjectUrl(blob);
  _createElement('a')
    ..href = url
    ..download = fileName
    ..click();
  // Give the browser a moment to start the download before revoking.
  await Future<void>.delayed(const Duration(seconds: 2));
  _revokeObjectUrl(url);
  return "your browser's downloads";
}
