import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:formcoach/features/form_coach/recording/pose_recording.dart';
import 'package:path_provider/path_provider.dart';

/// Saves a recording and returns where. Replaced in tests.
final saveRecordingProvider =
    Provider<Future<String> Function(PoseRecording recording)>(
      (ref) => _saveRecording,
    );

/// On Android the app's own external folder is used: it needs no permission
/// and `adb pull` can read it.
Future<String> _saveRecording(PoseRecording recording) async {
  final root =
      (Platform.isAndroid ? await getExternalStorageDirectory() : null) ??
      await getApplicationDocumentsDirectory();
  final folder = await Directory('${root.path}/recordings')
      .create(recursive: true);
  final file = File('${folder.path}/${recording.fileName}');
  await file.writeAsBytes(recording.encode(), flush: true);
  return file.path;
}
