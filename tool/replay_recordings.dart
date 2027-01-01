import 'dart:io';

import 'package:formcoach/features/form_coach/recording/pose_recording.dart';
import 'package:formcoach/features/form_coach/recording/replay.dart';

/// Replays recorded sets through the coach and compares the counts.
///
///     dart run tool/replay_recordings.dart recordings
void main(List<String> arguments) {
  final folder = Directory(arguments.firstOrNull ?? 'recordings');
  if (!folder.existsSync()) {
    stderr.writeln('No folder "${folder.path}".');
    exitCode = 2;
    return;
  }
  final files =
      folder
          .listSync(recursive: true)
          .whereType<File>()
          .where((file) => file.path.endsWith('.json.gz'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  var matching = 0;
  for (final file in files) {
    final name = file.uri.pathSegments.last;
    try {
      final result = replayRecording(
        PoseRecording.decode(file.readAsBytesSync()),
      );
      if (result.matches) matching++;
      stdout.writeln(result.report(name));
    } on FormatException catch (error) {
      stdout.writeln('UNREADABLE $name: ${error.message}');
    }
  }
  stdout.writeln('$matching of ${files.length} recordings counted right.');
  if (matching != files.length) exitCode = 1;
}
