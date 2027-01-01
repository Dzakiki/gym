import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// Keeps the screen on, or lets it time out again. During a set the phone is
/// propped up out of reach, and a screen that locks would end the set.
/// Replaced in tests.
final screenAwakeProvider = Provider<Future<void> Function(bool keepAwake)>(
  (ref) =>
      (keepAwake) => WakelockPlus.toggle(enable: keepAwake),
);
