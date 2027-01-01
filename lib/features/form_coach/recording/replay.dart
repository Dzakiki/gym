import 'package:formcoach/features/form_coach/engine/coach_session.dart';
import 'package:formcoach/features/form_coach/engine/exercise_definition.dart';
import 'package:formcoach/features/form_coach/engine/rep_scorer.dart';
import 'package:formcoach/features/form_coach/engine/setup_check.dart';
import 'package:formcoach/features/form_coach/exercises/registry.dart';
import 'package:formcoach/features/form_coach/pose/pose.dart';
import 'package:formcoach/features/form_coach/recording/pose_recording.dart';

/// What the coach made of a recorded set.
class ReplayResult {
  const ReplayResult({
    required this.recording,
    required this.definition,
    required this.setupPassedAt,
    required this.setupProblems,
    required this.reps,
    required this.partialCount,
    required this.holdTime,
    required this.score,
  });

  /// How far the seconds of a hold may be off: people count them roughly.
  static const holdTolerance = 2;

  final PoseRecording recording;
  final ExerciseDefinition definition;

  /// When the setup check let the set begin. Null if it never did, in which
  /// case the whole recording was coached.
  final Duration? setupPassedAt;

  /// How long each problem was seen before the set began.
  final Map<SetupProblem, Duration> setupProblems;
  final List<RepAnalysis> reps;
  final int partialCount;
  final Duration holdTime;
  final double? score;

  /// What the coach counted: repetitions, or seconds held.
  int get counted => definition.isHold ? holdTime.inSeconds : reps.length;

  bool get matches => definition.isHold
      ? (counted - recording.actual).abs() <= holdTolerance
      : counted == recording.actual;

  /// A few lines of text about this set, headed by [name].
  String report(String name) {
    String seconds(Duration d) =>
        '${(d.inMilliseconds / 1000).toStringAsFixed(1)} s';
    final passed = setupPassedAt;
    final problems = [
      for (final MapEntry(key: problem, value: time) in setupProblems.entries)
        '${problem.name} ${seconds(time)}',
    ];
    final unit = definition.isHold ? ' s held' : ' reps';
    return [
      '${matches ? 'OK' : 'DIFFERENT'} $name: counted $counted$unit, '
          'real ${recording.actual}, partial $partialCount, '
          'score ${score?.round() ?? '-'}',
      '  setup ${passed == null ? 'NEVER PASSED' : 'passed at '
                    '${seconds(passed)}'}'
          '${problems.isEmpty ? '' : ' (${problems.join(', ')})'}',
      for (final rep in reps) ...[
        '  rep ${rep.index}: score ${rep.score.round()}, '
            '${seconds(rep.summary.descent)} down, '
            '${seconds(rep.summary.ascent)} up'
            '${rep.faults.isEmpty ? '' : ', ${rep.faultCodes.join(', ')}'}',
        for (final MapEntry(key: metric, value: stats)
            in rep.summary.stats.entries)
          '    $metric ${stats.min.toStringAsFixed(2)} to '
              '${stats.max.toStringAsFixed(2)}, '
              'at bottom ${stats.atBottom.toStringAsFixed(2)}',
      ],
    ].join('\n');
  }
}

/// Runs [recording] through the setup check and the coach, as the app does
/// with the camera. Throws [FormatException] if its exercise has no coach.
ReplayResult replayRecording(PoseRecording recording) {
  final definition = coachDefinitionFor(recording.exercise);
  if (definition == null) {
    throw FormatException('No coach for exercise "${recording.exercise}".');
  }
  final frames = recording.frames;
  final setup = SetupCheck(definition: definition);
  final problems = <SetupProblem, Duration>{};
  var first = 0;
  Duration? passedAt;
  for (final (index, frame) in frames.indexed) {
    if (setup.update(frame).ready) {
      passedAt = frame.timestamp;
      first = index + 1;
      break;
    }
    final problem = setup.problemIn(frame);
    if (problem != null && index + 1 < frames.length) {
      final lasted = frames[index + 1].timestamp - frame.timestamp;
      problems[problem] = (problems[problem] ?? Duration.zero) + lasted;
    }
  }

  final session = CoachSession(definition: definition);
  final start = passedAt ?? Duration.zero;
  for (final frame in frames.skip(first)) {
    session.update(
      PoseFrame(
        timestamp: frame.timestamp - start,
        points: frame.points,
        width: frame.width,
      ),
    );
  }
  return ReplayResult(
    recording: recording,
    definition: definition,
    setupPassedAt: passedAt,
    setupProblems: problems,
    reps: session.reps,
    partialCount: session.partialCount,
    holdTime: session.holdTime,
    score: session.setScore,
  );
}
