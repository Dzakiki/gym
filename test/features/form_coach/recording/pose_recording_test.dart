import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:formcoach/features/form_coach/engine/geometry.dart';
import 'package:formcoach/features/form_coach/pose/pose.dart';
import 'package:formcoach/features/form_coach/recording/pose_recording.dart';

PoseRecording _recording(List<PoseFrame> frames) => PoseRecording(
  exercise: 'squat',
  actual: 8,
  recordedAt: DateTime(2027, 1, 2, 9, 5, 7),
  camera: 'back',
  frames: frames,
);

void main() {
  test('a recording survives being saved and read back', () {
    final read = PoseRecording.decode(
      _recording([
        const PoseFrame(
          timestamp: Duration(milliseconds: 40),
          width: 0.6667,
          points: {
            Landmark.nose: LandmarkPoint(Vec2(0.1234, 0.5), likelihood: 0.987),
            Landmark.rightFootIndex: LandmarkPoint(Vec2(-0.02, 1.1)),
          },
        ),
        const PoseFrame(timestamp: Duration(milliseconds: 80), points: {}),
      ]).encode(),
    );

    expect(read.exercise, 'squat');
    expect(read.actual, 8);
    expect(read.camera, 'back');
    expect(read.recordedAt, DateTime(2027, 1, 2, 9, 5, 7));
    final [first, second] = read.frames;
    expect(first.timestamp, const Duration(milliseconds: 40));
    expect(first.width, closeTo(0.6667, 1e-9));
    expect(first.points.keys, [Landmark.nose, Landmark.rightFootIndex]);
    expect(first.position(Landmark.nose)!.x, closeTo(0.1234, 1e-9));
    expect(first.points[Landmark.nose]!.likelihood, closeTo(0.987, 1e-9));
    expect(first.position(Landmark.rightFootIndex)!.x, closeTo(-0.02, 1e-9));
    expect(second.points, isEmpty);
    expect(second.width, isNull);
  });

  test('the file name says what was recorded', () {
    expect(_recording([]).fileName, 'squat_8_20270102-090507.json.gz');
  });

  test('landmarks are read by name, whatever their order in the file', () {
    final json = jsonDecode(
      utf8.decode(gzip.decode(_recording([]).encode())),
    ) as Map<String, Object?>;
    json['landmarks'] = ['leftHip', 'nose'];
    json['frames'] = [
      [
        0,
        null,
        null,
        [5000, 1000, 900],
      ],
    ];

    final read = PoseRecording.decode(
      gzip.encode(utf8.encode(jsonEncode(json))),
    );

    expect(read.frames.single.points.keys, [Landmark.nose]);
  });

  test('another format or damaged content is refused', () {
    final other = gzip.encode(utf8.encode('{"format": 99}'));
    expect(() => PoseRecording.decode(other), throwsFormatException);
    final incomplete = gzip.encode(utf8.encode('{"format": 1}'));
    expect(() => PoseRecording.decode(incomplete), throwsFormatException);
    expect(() => PoseRecording.decode([1, 2, 3]), throwsFormatException);
  });
}
