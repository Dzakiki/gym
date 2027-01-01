import 'dart:convert';
import 'dart:io';

import 'package:formcoach/features/form_coach/engine/geometry.dart';
import 'package:formcoach/features/form_coach/pose/pose.dart';

/// The poses of one real set, straight from the detector, with how many
/// repetitions it really had. Used to tune the coach; holds no pictures.
class PoseRecording {
  const PoseRecording({
    required this.exercise,
    required this.actual,
    required this.recordedAt,
    required this.camera,
    required this.frames,
  });

  static const format = 1;
  static const _positionScale = 10000;
  static const _likelihoodScale = 1000;

  /// The coach key, e.g. `squat`.
  final String exercise;

  /// What the athlete really did: repetitions, or seconds held for a hold.
  final int actual;
  final DateTime recordedAt;

  /// `back` or `front`.
  final String camera;
  final List<PoseFrame> frames;

  /// For example `squat_8_20270102-090507.json.gz`.
  String get fileName {
    String two(int n) => '$n'.padLeft(2, '0');
    final t = recordedAt;
    return '${exercise}_${actual}_${t.year}${two(t.month)}${two(t.day)}'
        '-${two(t.hour)}${two(t.minute)}${two(t.second)}.json.gz';
  }

  /// The compressed file content.
  List<int> encode() => gzip.encode(
    utf8.encode(
      jsonEncode({
        'format': format,
        'exercise': exercise,
        'actual': actual,
        'recordedAt': recordedAt.toIso8601String(),
        'camera': camera,
        'landmarks': [for (final l in Landmark.values) l.name],
        'frames': [for (final frame in frames) _encodeFrame(frame)],
      }),
    ),
  );

  static List<Object?> _encodeFrame(PoseFrame frame) => [
    frame.timestamp.inMilliseconds,
    if (frame.width case final width?) _scaled(width) else null,
    for (final landmark in Landmark.values)
      if (frame.points[landmark] case final point?)
        [
          _scaled(point.position.x),
          _scaled(point.position.y),
          (point.likelihood * _likelihoodScale).round(),
        ]
      else
        null,
  ];

  static int _scaled(double value) => (value * _positionScale).round();

  /// Reads what [encode] wrote. Throws [FormatException] for anything else.
  static PoseRecording decode(List<int> bytes) {
    try {
      final json =
          jsonDecode(utf8.decode(gzip.decode(bytes))) as Map<String, Object?>;
      if (json['format'] != format) {
        throw FormatException('Unknown recording format ${json['format']}.');
      }
      final landmarks = [
        for (final name in json['landmarks']! as List<Object?>)
          Landmark.values.byName(name! as String),
      ];
      return PoseRecording(
        exercise: json['exercise']! as String,
        actual: json['actual']! as int,
        recordedAt: DateTime.parse(json['recordedAt']! as String),
        camera: json['camera']! as String,
        frames: [
          for (final frame in json['frames']! as List<Object?>)
            _decodeFrame(frame! as List<Object?>, landmarks),
        ],
      );
    } on FormatException {
      rethrow;
    } on Object catch (error) {
      // Missing or mistyped fields, or content that is not gzip.
      throw FormatException('Not a readable pose recording: $error');
    }
  }

  static PoseFrame _decodeFrame(List<Object?> json, List<Landmark> landmarks) {
    final width = json[1] as int?;
    return PoseFrame(
      timestamp: Duration(milliseconds: json[0]! as int),
      width: width == null ? null : width / _positionScale,
      points: {
        for (final (index, landmark) in landmarks.indexed)
          if (json[index + 2] case [
            final int x,
            final int y,
            final int likelihood,
          ])
            landmark: LandmarkPoint(
              Vec2(x / _positionScale, y / _positionScale),
              likelihood: likelihood / _likelihoodScale,
            ),
      },
    );
  }
}
