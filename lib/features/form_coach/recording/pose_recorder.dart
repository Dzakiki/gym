import 'package:flutter/foundation.dart';
import 'package:formcoach/features/form_coach/pose/pose.dart';

/// Keeps the poses it is given between [start] and [stop].
class PoseRecorder extends ChangeNotifier {
  List<PoseFrame> _frames = [];
  bool _recording = false;

  bool get isRecording => _recording;

  /// A stopped recording that has not been saved or discarded yet.
  List<PoseFrame>? get unsaved =>
      _recording || _frames.isEmpty ? null : _frames;

  void start() {
    _frames = [];
    _recording = true;
    notifyListeners();
  }

  void add(PoseFrame frame) {
    if (_recording) _frames.add(frame);
  }

  void stop() {
    _recording = false;
    notifyListeners();
  }

  /// Forgets the stopped recording, once it is saved or not wanted.
  void clear() {
    _frames = [];
    notifyListeners();
  }
}
