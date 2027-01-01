import 'package:flutter_test/flutter_test.dart';
import 'package:formcoach/features/form_coach/demo/plank_synth.dart';
import 'package:formcoach/features/form_coach/demo/pose_synth.dart';
import 'package:formcoach/features/form_coach/engine/setup_check.dart';
import 'package:formcoach/features/form_coach/pose/pose.dart';
import 'package:formcoach/features/form_coach/recording/pose_recording.dart';
import 'package:formcoach/features/form_coach/recording/replay.dart';

PoseRecording _recording(String exercise, int actual, List<PoseFrame> frames) =>
    PoseRecording(
      exercise: exercise,
      actual: actual,
      recordedAt: DateTime(2027),
      camera: 'back',
      frames: frames,
    );

/// The same pose every 33 ms from [from] up to [to] milliseconds.
List<PoseFrame> _still(
  Map<Landmark, LandmarkPoint> points, {
  required int from,
  required int to,
}) => [
  for (var t = from; t < to; t += 33)
    PoseFrame(
      timestamp: Duration(milliseconds: t),
      points: points,
    ),
];

void main() {
  final standing = squatPose(kneeAngle: 172, torsoLean: 5, shinLean: 3);

  test('coaches the set after the setup check, as the app does', () {
    final result = replayRecording(
      _recording('squat', 3, [
        ..._still(const {}, from: 0, to: 2000),
        ..._still(standing, from: 2000, to: 3200),
        ...squatFrames(
          const SquatMotion(reps: 3),
          start: const Duration(milliseconds: 3200),
        ),
      ]),
    );

    expect(result.setupPassedAt!.inMilliseconds, closeTo(3000, 50));
    expect(result.setupProblems.keys, [SetupProblem.noPerson]);
    expect(
      result.setupProblems[SetupProblem.noPerson]!.inMilliseconds,
      closeTo(2000, 50),
    );
    expect(result.reps, hasLength(3));
    expect(result.counted, 3);
    expect(result.matches, isTrue);
  });

  test('a miscounted set does not match', () {
    final result = replayRecording(
      _recording('squat', 5, squatFrames(const SquatMotion(reps: 3))),
    );

    expect(result.counted, isNot(5));
    expect(result.matches, isFalse);
  });

  test('without a passed setup the whole recording is still coached', () {
    // Too far away throughout: everything drawn at 40% of the size.
    final result = replayRecording(
      _recording('squat', 2, [
        for (final frame in squatFrames(const SquatMotion(reps: 2)))
          PoseFrame(
            timestamp: frame.timestamp,
            points: {
              for (final MapEntry(key: landmark, value: point)
                  in frame.points.entries)
                landmark: LandmarkPoint(point.position * 0.4),
            },
          ),
      ]),
    );

    expect(result.setupPassedAt, isNull);
    expect(result.setupProblems.keys, [SetupProblem.tooFar]);
    expect(result.reps, hasLength(2));
  });

  test('a plank is compared by the seconds held, give or take two', () {
    PoseRecording plank(int actual) => _recording(
      'plank',
      actual,
      plankFrames(length: const Duration(seconds: 20))
          .map(
            (f) =>
                PoseFrame(timestamp: f.timestamp, points: f.points, width: 1),
          )
          .toList(),
    );

    expect(replayRecording(plank(19)).counted, closeTo(19, 1));
    expect(replayRecording(plank(19)).matches, isTrue);
    expect(replayRecording(plank(12)).matches, isFalse);
  });

  test('an exercise without a coach is refused', () {
    expect(
      () => replayRecording(_recording('yoga', 1, const [])),
      throwsFormatException,
    );
  });

  test('the report compares the counts and lists each rep', () {
    final report = replayRecording(
      _recording('squat', 3, squatFrames(const SquatMotion(reps: 2))),
    ).report('squat.json.gz');

    expect(report, startsWith('DIFFERENT squat.json.gz'));
    expect(report, contains('real 3'));
    expect(report, contains('rep 1'));
    expect(report, contains('knee_angle'));
  });
}
