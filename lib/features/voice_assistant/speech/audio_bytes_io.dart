import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

/// Reads a finished recording and deletes it immediately afterwards
/// (audio is sensitive: minimal retention).
Future<Uint8List> readAndDeleteRecording(String path) async {
  final f = File(path);
  final bytes = await f.readAsBytes();
  try {
    await f.delete();
  } catch (_) {}
  return bytes;
}

Future<void> deleteRecording(String? path) async {
  if (path == null) return;
  try {
    final f = File(path);
    if (await f.exists()) await f.delete();
  } catch (_) {}
}

Future<String> tempRecordingPath(String ext) async {
  final dir = await getTemporaryDirectory();
  return '${dir.path}/bolo_asha_${DateTime.now().millisecondsSinceEpoch}.$ext';
}
