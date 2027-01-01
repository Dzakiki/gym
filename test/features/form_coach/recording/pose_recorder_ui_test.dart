import 'package:camera/camera.dart' show CameraLensDirection;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:formcoach/features/form_coach/demo/pose_synth.dart';
import 'package:formcoach/features/form_coach/recording/pose_recording.dart';
import 'package:formcoach/features/form_coach/recording/recording_store.dart';

import '../../../helpers/app_harness.dart';
import '../../../helpers/fake_camera.dart';

/// The dropdown for the exercise has a text field too.
final _countField = find.descendant(
  of: find.byType(AlertDialog),
  matching: find.byType(TextField),
);

Future<void> _openCameraTest(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text('Profile'),
    ),
  );
  await settle(tester);
  await tester.tap(find.text('Camera test'));
  await settle(tester);
}

Future<void> _recordSquats(WidgetTester tester, FakeCamera camera) async {
  await tester.tap(find.text('Record poses'));
  await tester.pump();
  squatFrames(const SquatMotion(reps: 1)).forEach(camera.poses.controller.add);
  await tester.pump();
  await tester.tap(find.text('Stop and save'));
  await settle(tester);
}

void _recorderTest(
  String description,
  Future<void> Function(WidgetTester tester, FakeCamera camera) body, {
  required Future<String> Function(PoseRecording recording) save,
  List<bool>? awake,
}) {
  final cameras = FakeCameras();
  appTest(
    description,
    (tester, db) async {
      await _openCameraTest(tester);
      await body(tester, cameras.latest!);
    },
    openCamera: cameras.open,
    keepScreenAwake: (keepAwake) async => awake?.add(keepAwake),
    overrides: [saveRecordingProvider.overrideWithValue(save)],
  );
}

void main() {
  {
    final saved = <PoseRecording>[];
    final awake = <bool>[];
    _recorderTest(
      'records a set and saves it with the real count',
      (tester, camera) async {
        await _recordSquats(tester, camera);
        await tester.enterText(_countField, '12');
        await tester.pump();
        await tester.tap(find.text('Save'));
        await settle(tester);

        expect(saved.single.exercise, 'squat');
        expect(saved.single.actual, 12);
        expect(saved.single.camera, CameraLensDirection.back.name);
        expect(
          saved.single.frames,
          hasLength(squatFrames(const SquatMotion(reps: 1)).length),
        );
        expect(find.textContaining('/files/squat'), findsOneWidget);
        expect(awake, [true, false]);
      },
      save: (recording) async {
        saved.add(recording);
        return '/files/squat';
      },
      awake: awake,
    );
  }

  {
    var attempts = 0;
    _recorderTest(
      'a recording that could not be saved is kept for another try',
      (tester, camera) async {
        await _recordSquats(tester, camera);
        await tester.enterText(_countField, '1');
        await tester.pump();
        await tester.tap(find.text('Save'));
        await settle(tester);
        expect(find.textContaining('disk full'), findsOneWidget);

        await tester.tap(find.text('Save the recording'));
        await settle(tester);
        await tester.enterText(_countField, '1');
        await tester.pump();
        await tester.tap(find.text('Save'));
        await settle(tester);
        expect(find.textContaining('/files/squat'), findsOneWidget);
      },
      save: (_) async {
        if (attempts++ == 0) throw Exception('disk full');
        return '/files/squat';
      },
    );
  }

  _recorderTest('the camera cannot be switched while recording', (
    tester,
    camera,
  ) async {
    await tester.tap(find.text('Record poses'));
    await tester.pump();

    final flip = find.ancestor(
      of: find.byIcon(Icons.cameraswitch_outlined),
      matching: find.byType(IconButton),
    );
    expect(tester.widget<IconButton>(flip).onPressed, isNull);
  }, save: (_) async => '');
}
