import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// On web the recorder returns a blob: URL.
Future<Uint8List> readAndDeleteRecording(String path) async {
  final res = await http.get(Uri.parse(path));
  return res.bodyBytes;
}

Future<void> deleteRecording(String? path) async {}

Future<String> tempRecordingPath(String ext) async => 'bolo_asha.$ext';
