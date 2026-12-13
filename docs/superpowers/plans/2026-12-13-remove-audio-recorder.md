# Remove the Audio Recorder Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Remove the card creator's Audio Recorder enhancement, its dialog,
and the two packages only it uses.

**Architecture:** Pure deletion: the enhancement is a plain instance in
`AppModel.populateEnhancements`; nothing persisted refers to it, so no schema
change.

**Tech Stack:** Flutter/Dart, slang, Android manifest merger.

**Spec:** `docs/superpowers/specs/2026-12-13-remove-audio-recorder-design.md`

## Global Constraints

- No schema change, no migration.
- `flutter analyze` reports no issues, infos included; `flutter test` passes.
- `lib/i18n/strings.g.dart` and `pubspec.lock` are regenerated, never
  hand-edited.
- Do not run `dart format` on existing files.
- Keep `just_audio` and `audio_session`.
- Commit with jj (`jj describe -m ...` then `jj new`), messages ending with
  the session's attribution lines.

## Review Focus

- Pick Audio on the Audio field still works after its folder rename: it
  deletes and recreates its own folder, so the old `audioRecorder` folder is
  simply left unused (manual check on device; no test touches it).
- The APK no longer requests `RECORD_AUDIO`: checked in Task 1 Step 6 against
  the merged manifest.
- No other code imported `permission_handler` or `record_mp3_plus`: covered
  by `flutter analyze` in Task 1 Step 7.

---

### Task 1: Remove the recorder and its dependencies

**Files:**
- Delete: `lib/src/creator/enhancements/audio_recorder_enhancement.dart`
- Delete: `lib/src/pages/implementations/audio_recorder_page.dart`
- Modify: `lib/creator.dart` (the `audio_recorder_enhancement.dart` export)
- Modify: `lib/pages.dart` (the `audio_recorder_page.dart` export)
- Modify: `lib/src/models/app_model.dart` (the
  `AudioRecorderEnhancement(field: AudioField.instance),` line in
  `populateEnhancements`)
- Modify: `lib/src/creator/enhancements/pick_audio_enhancement.dart`
  (`'${appDirDoc.path}/audioRecorder'` → `'${appDirDoc.path}/pickAudio'`)
- Modify: `pubspec.yaml`, `pubspec.lock`
- Modify: `docs/TOOLCHAIN.md`
- Modify: `lib/i18n/strings.i18n.json`, `lib/i18n/strings.g.dart`
- Modify: `android/app/src/main/AndroidManifest.xml`

- [ ] **Step 1: Delete the code**

Delete the two files, the two barrel exports, the registration line, and
rename the Pick Audio folder as listed above.

- [ ] **Step 2: Drop the packages**

In `pubspec.yaml`, remove `permission_handler: ^12.0.3` with its four-line
`# Held at 12.x` comment, and `record_mp3_plus: ^1.5.0`. In
`docs/TOOLCHAIN.md`, remove the `permission_handler` row of the pins table.
Run `flutter pub get`.

- [ ] **Step 3: Drop the strings**

Remove `dialog_record`, `dialog_stop` and `no_audio_file` from
`lib/i18n/strings.i18n.json` (keep `dialog_save`). First check each with
`grep -rn "t\.<key>\b" lib/src`: it must have no match left. Run
`dart run slang`.

- [ ] **Step 4: Check for leftovers**

Run: `grep -rniE "record_mp3|permission_handler|AudioRecorder|audio_recorder|audioRecorder" lib test docs android pubspec.yaml CLAUDE.md DEBT.md vendor --exclude-dir=superpowers`
Expected: only the manifest comment fixed in Step 6 (if anything matches in
generated Android files that are not tracked, ignore them).

- [ ] **Step 5: Build a debug APK**

Run: `flutter build apk --debug`
Expected: builds.

- [ ] **Step 6: Fix the manifest comment from the merger report**

Read `build/app/outputs/logs/manifest-merger-debug-report.txt`.
- `RECORD_AUDIO` must not appear in the merged manifest
  (`build/app/intermediates/merged_manifests/debug/processDebugManifest/AndroidManifest.xml`
  or wherever this AGP version puts it: `find build/app/intermediates -name AndroidManifest.xml -path '*merged*'`).
- For each of `READ_EXTERNAL_STORAGE` and `WRITE_EXTERNAL_STORAGE`, find
  which library still declares it. Keep the `tools:node="remove"` entry of
  each one a library still declares, and delete the entry of one no library
  declares any more. Rewrite the comment to name the declaring plugin(s) in
  place of `record_mp3_plus`, keeping the reason: the app reads only what
  the system picker hands it (and writes only to its own storage, if a write
  entry stays).

- [ ] **Step 7: Verify**

Run: `flutter analyze`
Expected: `No issues found!`

Run: `flutter test`
Expected: all tests pass.

- [ ] **Step 8: Commit**

```bash
jj describe -m "Remove the audio recorder

The card creator's Audio Recorder enhancement and its dialog are gone,
with record_mp3_plus and permission_handler, which only it used: the app
no longer asks for the microphone. Pick Audio's temporary folder is
renamed to match.

<attribution lines>"
jj new
```

### Task 2: Delete the design and plan docs

- [ ] **Step 1:** After the user has checked the change on device, delete
  `docs/superpowers/specs/2026-12-13-remove-audio-recorder-design.md` and
  this plan, and commit (`Drop the audio recorder's design docs`). Nothing
  else may refer to them.
