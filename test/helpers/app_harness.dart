import 'package:camera/camera.dart' show CameraException, CameraLensDirection;
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:formcoach/app/app.dart';
import 'package:formcoach/data/local/app_database.dart';
import 'package:formcoach/data/providers.dart';
import 'package:formcoach/data/seed/exercise_seeder.dart';
import 'package:formcoach/data/seed/seed_service.dart';
import 'package:formcoach/data/seed/template_seeder.dart';
import 'package:formcoach/features/form_coach/camera/camera_pose_source.dart';
import 'package:formcoach/features/form_coach/coach_controller.dart';
import 'package:formcoach/features/form_coach/coach_input.dart';
import 'package:formcoach/features/form_coach/cue_player.dart';
import 'package:formcoach/features/form_coach/screen_awake.dart';
import 'package:formcoach/features/settings/settings_providers.dart';
import 'package:formcoach/features/workout/rest_alarm.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'file_asset_bundle.dart';

/// Runs [body] against the full app on a seeded in-memory database.
///
/// Drift schedules a timer when a stream is cancelled, so the widget tree is
/// disposed and one more frame is pumped before the test ends.
void appTest(
  String description,
  Future<void> Function(WidgetTester tester, AppDatabase db) body, {
  List<Override> overrides = const [],
  Map<String, Object> initialSettings = const {},
  RestAlarm restAlarm = const SilentRestAlarm(),
  CoachInput coachInput = CoachInput.demo,
  Future<CameraPoseSource> Function(CameraLensDirection lens)? openCamera,
  Future<void> Function(bool keepAwake)? keepScreenAwake,
}) {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets(description, (tester) async {
    tester.view
      ..physicalSize = const Size(800, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final db = AppDatabase(NativeDatabase.memory());
    DateTime clock() => DateTime.utc(2026, 9, 20);
    final bundle = FileAssetBundle();
    // Reading asset files is real I/O, which needs the real (not fake) clock.
    await tester.runAsync(
      () => SeedService(
        exercises: ExerciseSeeder(
          database: db,
          assetBundle: bundle,
          clock: clock,
        ),
        templates: TemplateSeeder(
          database: db,
          assetBundle: bundle,
          clock: clock,
        ),
      ).seedAll(),
    );

    SharedPreferences.setMockInitialValues(initialSettings);
    final preferences = await tester.runAsync(SharedPreferences.getInstance);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          sharedPreferencesProvider.overrideWithValue(preferences!),
          // Never touch the real speech engine in tests.
          cuePlayerProvider.overrideWithValue(const SilentCuePlayer()),
          // Nor the notification plugin.
          restAlarmProvider.overrideWithValue(restAlarm),
          // Nor the camera, which tests don't have.
          openCameraProvider.overrideWithValue(
            openCamera ??
                (lens) async => throw CameraException('NoCamera', 'No camera.'),
          ),
          // Nor the plugin that keeps the screen on.
          screenAwakeProvider.overrideWithValue(
            keepScreenAwake ?? (keepAwake) async {},
          ),
          // The coach runs the demo unless a test asks for the camera.
          defaultCoachInputProvider.overrideWithValue(coachInput),
          ...overrides,
        ],
        child: const FormCoachApp(),
      ),
    );
    await tester.pumpAndSettle();

    await body(tester, db);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
    await db.close();
  });
}

/// Opens the Workouts tab from the home screen.
Future<void> openWorkoutsTab(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text('Workouts'),
    ),
  );
  await tester.pumpAndSettle();
}

/// Lets pending database work and animations finish.
///
/// `pumpAndSettle` alone returns immediately when no frame is scheduled, even
/// while the app is still waiting for a database future.
Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pumpAndSettle();
}
