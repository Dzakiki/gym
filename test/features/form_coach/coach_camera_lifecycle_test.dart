import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:formcoach/features/form_coach/coach_input.dart';
import 'package:formcoach/features/form_coach/demo/pose_synth.dart';
import 'package:formcoach/features/form_coach/pose/pose.dart';

import '../../helpers/app_harness.dart';
import '../../helpers/fake_camera.dart';

const _back = CameraLensDirection.back;
const _front = CameraLensDirection.front;

/// Opens the squat coach. Pumps fixed frames instead of settling: the
/// spinner shown while the camera opens never settles.
Future<void> _openSquatCoach(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text('Coach'),
    ),
  );
  await settle(tester);
  await tester.tap(find.text('Squat'));
  await _pump(tester);
}

Future<void> _pump(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void _leaveApp(WidgetTester tester) => tester.binding
  ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
  ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
  ..handleAppLifecycleStateChanged(AppLifecycleState.paused);

void _returnToApp(WidgetTester tester) => tester.binding
  ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
  ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
  ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);

/// Starts a set and stands still in place until it is running.
Future<void> _startSet(WidgetTester tester, FakeCamera camera) async {
  await tester.tap(find.text('Start'));
  await tester.pump();
  for (var t = 0; t <= 1100; t += 33) {
    camera.poses.controller.add(
      PoseFrame(
        timestamp: Duration(milliseconds: t),
        points: squatPose(kneeAngle: 172, torsoLean: 5, shinLean: 3),
      ),
    );
  }
  await tester.pump();
  await tester.pump();
  expect(find.text('Stop'), findsOneWidget);
}

/// Registers a test of the squat coach on fake cameras, explainer seen.
void _cameraTest(
  String description,
  Future<void> Function(WidgetTester tester) body, {
  required FakeCameras cameras,
  Future<void> Function(bool keepAwake)? keepScreenAwake,
}) => appTest(
  description,
  (tester, db) => body(tester),
  coachInput: CoachInput.camera,
  openCamera: cameras.open,
  keepScreenAwake: keepScreenAwake,
  initialSettings: {'camera_explained': true},
);

void main() {
  {
    final closing = Completer<void>.sync();
    final cameras = FakeCameras(
      openings: [(lens) async => FakeCamera(lens, closing: closing.future)],
    );
    _cameraTest('leaving while the camera switches is safe', (tester) async {
      await _openSquatCoach(tester);
      await tester.tap(find.byTooltip('Switch camera'));
      await tester.pump();
      await tester.pageBack();
      await _pump(tester);

      closing.complete();
      await _pump(tester);

      expect(tester.takeException(), isNull);
      expect(cameras.opened, [_back]);
    }, cameras: cameras);
  }

  {
    final opening = Completer<FakeCamera>.sync();
    final closing = Completer<void>.sync();
    final cameras = FakeCameras(openings: [(_) => opening.future]);
    _cameraTest('the camera opens again after a visit to another app that '
        'began while it was opening', (tester) async {
      await _openSquatCoach(tester);
      _leaveApp(tester);
      opening.complete(FakeCamera(_back, closing: closing.future));
      await tester.idle();
      _returnToApp(tester);
      await tester.pump();
      closing.complete();
      await _pump(tester);

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byType(CameraPreview), findsOneWidget);
    }, cameras: cameras);
  }

  {
    final closing = Completer<void>.sync();
    final cameras = FakeCameras(
      openings: [(lens) async => FakeCamera(lens, closing: closing.future)],
    );
    _cameraTest('a switched camera waits until the app is back', (
      tester,
    ) async {
      await _openSquatCoach(tester);
      await tester.tap(find.byTooltip('Switch camera'));
      _leaveApp(tester);
      closing.complete();
      await tester.idle();
      expect(cameras.opened, [_back], reason: 'nothing opens in background');

      _returnToApp(tester);
      await _pump(tester);
      expect(cameras.opened, [_back, _front]);
      expect(find.byType(CameraPreview), findsOneWidget);
    }, cameras: cameras);
  }

  {
    final camera = FakeCamera(_back);
    final cameras = FakeCameras(
      openings: [
        (_) async => camera,
        (_) async => throw CameraException('InUse', 'Taken.'),
      ],
    );
    _cameraTest('results can still be closed when the camera fails after '
        'the set', (tester) async {
      await _openSquatCoach(tester);
      await _startSet(tester, camera);
      _leaveApp(tester);
      await tester.idle();
      _returnToApp(tester);
      await _pump(tester);

      expect(camera.disposed, isTrue);
      expect(find.text('The camera could not be opened'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
      final again = find.widgetWithText(OutlinedButton, 'Again');
      expect(tester.widget<OutlinedButton>(again).onPressed, isNull);
    }, cameras: cameras);
  }

  {
    final awake = <bool>[];
    final cameras = FakeCameras();
    _cameraTest(
      'the screen stays on from Start until the set ends',
      (tester) async {
        await _openSquatCoach(tester);
        expect(awake, isNot(contains(true)));

        await _startSet(tester, cameras.latest!);
        expect(awake.last, isTrue);

        await tester.tap(find.text('Stop'));
        await _pump(tester);
        expect(awake.last, isFalse);
      },
      cameras: cameras,
      keepScreenAwake: (keepAwake) async => awake.add(keepAwake),
    );
  }

  {
    final awake = <bool>[];
    final cameras = FakeCameras();
    _cameraTest(
      'the screen may turn off again after leaving during a set',
      (tester) async {
        await _openSquatCoach(tester);
        await _startSet(tester, cameras.latest!);
        await tester.pageBack();
        await _pump(tester);

        expect(awake.last, isFalse);
      },
      cameras: cameras,
      keepScreenAwake: (keepAwake) async => awake.add(keepAwake),
    );
  }

  {
    final camera = FakeCamera(
      _back,
      orientation: DeviceOrientation.landscapeLeft,
    );
    final cameras = FakeCameras(openings: [(_) async => camera]);
    _cameraTest('hints fit on the screen in landscape', (tester) async {
      await _openSquatCoach(tester);
      tester.view.physicalSize = const Size(800, 360);
      await _pump(tester);
      await tester.tap(find.text('Start'));
      await _pump(tester);

      final hint = tester.getRect(find.text('Get into position'));
      final button = tester.getRect(find.text('Cancel'));
      expect(hint.bottom, lessThan(button.top));
    }, cameras: cameras);
  }
}
