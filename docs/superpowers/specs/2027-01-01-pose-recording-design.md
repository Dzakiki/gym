# Pose recording for tuning

## Why

Every coach threshold was worked out on generated poses. To tune them we need
real sets. A set is recorded once on the phone, then replayed through the coach
on a PC as often as needed.

Out of scope: a replay screen for users (planned separately; it can reuse the
file format) and recording video.

## On the phone

Profile > Camera test gets a "Record poses" section: pick the exercise, press
record, walk into place, do the set, come back and press stop. The app asks for
the real number of reps (or seconds held for a plank), then saves the file.
Walking in and out is recorded on purpose, so the setup check is tested too.
The screen stays on while recording.

## The file

`<exercise>_<count>_<date>-<time>.json.gz`, in the app's own external files
folder, where `adb pull` can reach it without a storage permission:

- `format` (1), `exercise`, `actual` (reps or seconds), `recordedAt`, `camera`
- `landmarks`: the names, in the order used by the frames
- `frames`: `[milliseconds, width, point, point...]`, a point being
  `[x, y, likelihood]` in thousandths (positions in ten-thousandths), or null

The raw detector output is stored, before smoothing, so smoothing can be tuned
too. There are no pictures in it. The files still describe a real person's
body and movement and this repository is public, so `recordings/` is ignored by
git. Committing any as test fixtures is a separate decision.

## On the PC

`dart run tool/replay_recordings.dart recordings` runs each file through
`SetupCheck` and `CoachSession`, as the app does, and prints the counted
against the real number, when setup passed and what held it up, and each rep's
score, faults and range. If setup never passes, the whole recording is coached
anyway and marked as such, so its exercise limits can still be looked at.

## Errors

A file with another format number, an unknown exercise or unreadable content
is reported by name, and the other files are still replayed. If saving fails
on the phone, the message is shown and the recording is kept for another try.
