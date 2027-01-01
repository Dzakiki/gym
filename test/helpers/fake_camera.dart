import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:formcoach/features/form_coach/camera/camera_pose_source.dart';
import 'package:formcoach/features/form_coach/camera/frame_stats.dart';
import 'package:formcoach/features/form_coach/pose/pose.dart';

import 'controlled_pose_source.dart';

/// A camera that shows an empty preview and the poses a test pushes into it.
class FakeCamera implements CameraPoseSource {
  FakeCamera(
    this.lens, {
    DeviceOrientation orientation = DeviceOrientation.portraitUp,
    this.closing,
  }) : controller = _previewOnly(lens, orientation);

  final CameraLensDirection lens;

  /// When given, [dispose] takes until this completes.
  final Future<void>? closing;

  /// Push poses in here.
  final poses = ControlledPoseSource();

  bool disposed = false;

  @override
  Stream<PoseFrame> frames() => poses.frames();

  @override
  final CameraController controller;

  @override
  final ValueNotifier<FrameStats> stats = ValueNotifier(const FrameStats());

  @override
  bool get isFrontCamera => lens == CameraLensDirection.front;

  @override
  Future<void> startRecording() => throw UnimplementedError();

  @override
  Future<XFile> stopRecording() => throw UnimplementedError();

  @override
  Future<void> dispose() async {
    disposed = true;
    await closing;
  }

  static CameraController _previewOnly(
    CameraLensDirection lens,
    DeviceOrientation orientation,
  ) {
    final description = CameraDescription(
      name: lens.name,
      lensDirection: lens,
      sensorOrientation: 90,
    );
    return CameraController(description, ResolutionPreset.medium)
      ..value = CameraValue.uninitialized(description).copyWith(
        isInitialized: true,
        previewSize: const Size(720, 480),
        deviceOrientation: orientation,
      );
  }
}

/// Opens [FakeCamera]s and remembers them. Each call takes the next of
/// [openings] (for example a slow or failing one), or else opens at once.
class FakeCameras {
  FakeCameras({this.openings = const []});

  final List<Future<CameraPoseSource> Function(CameraLensDirection lens)>
  openings;
  final opened = <CameraLensDirection>[];
  FakeCamera? latest;

  Future<CameraPoseSource> open(CameraLensDirection lens) {
    final index = opened.length;
    opened.add(lens);
    if (index < openings.length) return openings[index](lens);
    return Future.value(latest = FakeCamera(lens));
  }
}
