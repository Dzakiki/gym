import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:formcoach/features/form_coach/engine/exercise_definition.dart';
import 'package:formcoach/features/form_coach/exercises/registry.dart';
import 'package:formcoach/features/form_coach/recording/pose_recorder.dart';
import 'package:formcoach/features/form_coach/recording/pose_recording.dart';
import 'package:formcoach/features/form_coach/recording/recording_store.dart';
import 'package:formcoach/features/form_coach/screen_awake.dart';

/// Records the poses of a real set, with the real count, for tuning the
/// coach.
class PoseRecorderPanel extends ConsumerStatefulWidget {
  const PoseRecorderPanel({
    required this.recorder,
    required this.camera,
    super.key,
  });

  final PoseRecorder recorder;

  /// `back` or `front`, stored with the recording.
  final String camera;

  @override
  ConsumerState<PoseRecorderPanel> createState() => _PoseRecorderPanelState();
}

class _PoseRecorderPanelState extends ConsumerState<PoseRecorderPanel>
    with AutomaticKeepAliveClientMixin {
  ExerciseDefinition _exercise = coachExercises.values.first;
  late final Future<void> Function(bool keepAwake) _keepScreenAwake;
  String? _message;

  PoseRecorder get _recorder => widget.recorder;

  /// Scrolling this out of view must not lose the chosen exercise.
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _keepScreenAwake = ref.read(screenAwakeProvider);
  }

  @override
  void dispose() {
    if (_recorder.isRecording) unawaited(_keepScreenAwake(false));
    super.dispose();
  }

  void _start() {
    setState(() => _message = null);
    _recorder.start();
    unawaited(_keepScreenAwake(true));
  }

  Future<void> _stop() async {
    _recorder.stop();
    unawaited(_keepScreenAwake(false));
    if (_recorder.unsaved == null) {
      setState(() => _message = 'No poses were recorded.');
      return;
    }
    await _save();
  }

  Future<void> _save() async {
    final frames = _recorder.unsaved;
    if (frames == null) return;
    final actual = await showDialog<int>(
      context: context,
      builder: (_) => _ActualCountDialog(isHold: _exercise.isHold),
    );
    // Closed without an answer: the recording stays, to be saved later.
    if (actual == null || !mounted) return;
    try {
      final path = await ref.read(saveRecordingProvider)(
        PoseRecording(
          exercise: _exercise.key,
          actual: actual,
          recordedAt: DateTime.now(),
          camera: widget.camera,
          frames: frames,
        ),
      );
      if (!mounted) return;
      _recorder.clear();
      setState(() => _message = 'Saved to $path');
    } on Object catch (error) {
      if (mounted) setState(() => _message = 'Saving failed: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final message = _message;
    return ListenableBuilder(
      listenable: _recorder,
      builder: (context, _) {
        final recording = _recorder.isRecording;
        final unsaved = _recorder.unsaved != null;
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownMenuFormField<ExerciseDefinition>(
                // The exercise belongs to the recording until it is saved.
                enabled: !recording && !unsaved,
                label: const Text('Exercise to record'),
                initialSelection: _exercise,
                expandedInsets: EdgeInsets.zero,
                requestFocusOnTap: false,
                dropdownMenuEntries: [
                  for (final exercise in coachExercises.values)
                    DropdownMenuEntry(value: exercise, label: exercise.name),
                ],
                onSelected: (exercise) {
                  if (exercise != null) setState(() => _exercise = exercise);
                },
              ),
              const SizedBox(height: 8),
              if (recording)
                FilledButton.icon(
                  icon: const Icon(Icons.stop),
                  label: const Text('Stop and save'),
                  onPressed: _stop,
                )
              else if (unsaved) ...[
                FilledButton(
                  onPressed: _save,
                  child: const Text('Save the recording'),
                ),
                TextButton(
                  onPressed: _recorder.clear,
                  child: const Text('Discard it'),
                ),
              ] else
                FilledButton.icon(
                  icon: const Icon(Icons.accessibility_new),
                  label: const Text('Record poses'),
                  onPressed: _start,
                ),
              const SizedBox(height: 8),
              Text(
                message ??
                    'Saves body points only, no video. Press record, walk '
                        'into place, do the set, then come back and stop.',
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Asks what was really done. Gives null if closed without an answer.
class _ActualCountDialog extends StatefulWidget {
  const _ActualCountDialog({required this.isHold});

  final bool isHold;

  @override
  State<_ActualCountDialog> createState() => _ActualCountDialogState();
}

class _ActualCountDialogState extends State<_ActualCountDialog> {
  int? _count;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.isHold ? 'Seconds really held' : 'Reps really done'),
    content: TextField(
      autofocus: true,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      onChanged: (text) => setState(() => _count = int.tryParse(text)),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Not now'),
      ),
      FilledButton(
        onPressed: _count == null ? null : () => Navigator.pop(context, _count),
        child: const Text('Save'),
      ),
    ],
  );
}
