# Toolchain Bump Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Move the build to current packages, Flutter 3.50.3 (with the AGP, KGP and Gradle it requires) and compileSdk 37, without changing runtime behaviour.

**Architecture:** Three bumps, each its own jj change, each passing the full gate before the next starts, so a break has one suspect. Small fixes ride in the change whose files they touch.

**Tech Stack:** Flutter/Dart, Gradle (Groovy DSL), AGP, Kotlin Gradle Plugin, jj.

**Spec:** `docs/superpowers/specs/2026-12-13-toolchain-bump-design.md`

## Global Constraints

- Target versions: Flutter 3.50.3, AGP 9.3.1, KGP 2.4.20, Gradle 9.5.0, compileSdk 37. targetSdk stays 32; minSdk stays 24; NDK stays `flutter.ndkVersion`.
- No major-version package bumps: `pubspec.yaml` constraints change only where the resolver needs it.
- The three AGP opt-out flags in `android/gradle.properties` stay.
- `flutter analyze` must report no issues, infos included. Fix, never suppress.
- Generated files are committed and must match a fresh regeneration.
- Do not run `dart format` on existing files.
- Android commands run with `ANDROID_HOME=/home/blastrock/android/android-sdk-linux`; `./gradlew` also needs `JAVA_HOME=/usr/lib/jvm/java-21-openjdk-amd64`.
- Commit each task with `jj describe -m "<message>"` then `jj new`, ending the message with the session's attribution lines. Never move bookmarks or push.
- If a step's result contradicts the spec (a new error, a refused version, a plugin that no longer builds), stop and report to the user rather than working around it.

## Review Focus

A toolchain bump changes no behaviour the tests can see; what bites shows up on a device. These five go on the device checklist the user runs at the end (Task 4):

- A release build crashes at startup or on first use of a plugin, because the new R8 strips a reflectively created class (release only; debug is fine).
- Dictionary import or search fails because the `sqlite3` build hook's native library did not land in the APK.
- Anki export fails (the AnkiDroid API comes from JitPack, `Anki-Android:2.17alpha14`).
- The ttu or manga WebView shows a blank page (asset loader / `flutter_inappwebview` regressions).
- The file picker (book, manga or dictionary import) returns nothing.

---

## The gate

Every task ends by running this, from the repository root. Each line must pass:

```sh
flutter pub get
dart run build_runner build --delete-conflicting-outputs
dart run slang
dart run drift_dev schema dump lib/src/database/app_database.dart drift_schemas/
dart run drift_dev schema generate drift_schemas/ test/database/generated/
jj diff --stat          # only the files the task meant to change, plus regenerated output it explains
flutter analyze         # "No issues found!"
flutter test            # "All tests passed!"
node --test test/manga_reader/*.test.mjs   # fail 0
ANDROID_HOME=/home/blastrock/android/android-sdk-linux flutter build apk --debug 2>&1 | tee /tmp/claude-1000/s/642244343460/scratchpad/build-<task>.log
```

The release R8 pass (no signing needed: R8 runs before signing):

```sh
cd android && ANDROID_HOME=/home/blastrock/android/android-sdk-linux JAVA_HOME=/usr/lib/jvm/java-21-openjdk-amd64 ./gradlew :app:minifyReleaseWithR8
```

If it fails on signing rather than on R8, stop and ask the user to run `tool/build_release.sh`.

---

### Task 0: Baseline

**Files:** none.

- [ ] **Step 1:** Confirm `flutter --version` reports 3.47.7 and `jj st` shows an empty working copy on top of the design commit.
- [ ] **Step 2:** Run the gate as is. Save the debug build log as `build-baseline.log`. Every later build log is compared against it: a new `WARNING`, deprecation or "unsupported" line counts as a finding to report.

### Task 1: Packages within their constraints

**Files:**
- Modify: `pubspec.lock`
- Modify, only if regeneration changes them: `*.g.dart`, `*.mapper.dart`, `lib/i18n/strings.g.dart`, `test/database/generated/`

- [ ] **Step 1:** Run `flutter pub upgrade` (no `--major-versions`). Expected: `pubspec.yaml` unchanged; `flutter pub outdated` shows nothing left in the "Upgradable" column ahead of "Current".
- [ ] **Step 2:** Run the gate. Commit any regenerated output that `drift_dev` 2.36, `dart_mappable_builder` 4.11 or `sqlparser` 0.46 produce. Fix new analyzer infos in place.
- [ ] **Step 3:** If any upgraded package has an `android/` directory (check `git diff pubspec.lock` against the package's pub cache directory), run the R8 seeds check from `docs/TOOLCHAIN.md` ("R8's strict keep rules"): diff `build/app/outputs/mapping/release/seeds.txt` between the normal R8 run and one with `-Pandroid.r8.strictFullModeForKeepRules=false`. Every no-arg constructor only the second keeps must be one the app calls directly; otherwise stop and report.
- [ ] **Step 4:** Commit: `Upgrade packages within their constraints`.

### Task 2: Flutter 3.50.3 with AGP 9.3.1, KGP 2.4.20 and Gradle 9.5.0

**Files:**
- Modify: `android/settings.gradle:21-24` (the plugin versions, and the comment's "Flutter 3.47" → "Flutter 3.50")
- Modify: `android/gradle/wrapper/gradle-wrapper.properties` (`distributionUrl` → `gradle-9.5.0-all.zip`)
- Modify: `.github/workflows/main.yml:14` (`flutter-version: 3.50.3`)
- Delete: `.fvmrc` (stale at 3.44.8 and unused; `docs/TOOLCHAIN.md` and CI record the version)
- Modify: `.gitignore` (drop the `# FVM Version Cache` / `.fvm/` lines)
- Modify: `pubspec.yaml` `environment:` (`sdk: ^<Dart version of 3.50.3>`, `flutter: ^3.50.0`)
- Modify: `pubspec.lock`
- Modify: `docs/TOOLCHAIN.md` (versions table; "AGP 9 and its opt-out flags" first paragraph: "on Flutter 3.47" → "on Flutter 3.50"; JDK row: Flutter's floor is still 17)
- Modify, if needed: `DEBT.md` ("AGP 9 runs with three opt-out flags")

- [ ] **Step 1: Ask the user before upgrading the SDK.** `~/android/flutter` is the machine-wide SDK (a git checkout, local `stable` at 3.47.7, `origin/stable` already at 3.50.3). `flutter upgrade` moves it for every project on the machine. Once they agree, run it. Expected: `flutter --version` reports 3.50.3; note its Dart version.
- [ ] **Step 2:** Edit the files listed above to the target versions, delete `.fvmrc` and drop the two FVM lines from `.gitignore`.
- [ ] **Step 3:** Run the gate. Expected in the build log, compared with the baseline: no `DependencyVersionChecker` error or warning about Gradle, AGP, KGP or Java. The warning naming plugins that apply KGP may remain; anything else new is a finding to report.
- [ ] **Step 4:** Check the three opt-out flags still hold: the build log shows AGP's deprecation notice for each, and nothing says one was removed or ignored. Check whether `flutter_image_compress_common` still applies KGP itself and whether `flutter_inappwebview_android` still calls `getDefaultProguardFile('proguard-android.txt')` (look in their pub cache directories at the resolved versions). Update `DEBT.md` and `docs/TOOLCHAIN.md` only if one of them moved.
- [ ] **Step 5:** Run the R8 seeds check (AGP 9.3 ships a newer R8), as in Task 1 Step 3.
- [ ] **Step 6:** Commit: `Move to Flutter 3.50.3, AGP 9.3.1, KGP 2.4.20 and Gradle 9.5.0`.

### Task 3: compileSdk 37

**Files:**
- Modify: `android/app/build.gradle` (`compileSdk = 37`; the `targetSdk` comment: drop "the audio_service foreground-service manifest work")
- Modify: `android/settings.gradle` (the shim's `compileSdk = 36` → `37`)
- Modify: `docs/TOOLCHAIN.md` (`compileSdk / targetSdk / minSdk` row → `37 / 32 / 24`)

- [ ] **Step 1:** Edit the three files.
- [ ] **Step 2:** Run the gate. If the build log says AGP 9.3.1 does not support compileSdk 37 (a "recommend using a newer Android Gradle plugin" warning or an error), revert to 36 in both Gradle files and in `TOOLCHAIN.md`, keep the comment fix, and report it to the user.
- [ ] **Step 3:** Commit: `Compile against SDK 37` (or, if reverted, `Drop the audio_service mention from the targetSdk comment`).

### Task 4: Hand-off and cleanup

**Files:**
- Delete: `docs/superpowers/specs/2026-12-13-toolchain-bump-design.md`, `docs/superpowers/plans/2026-12-13-toolchain-bump.md`

- [ ] **Step 1:** Give the user the Review Focus list as a device checklist, to run on a signed release build (`tool/build_release.sh`), together with any findings reported along the way.
- [ ] **Step 2:** Once the user confirms the device check, check nothing refers to the design or plan docs (`grep -rn 'superpowers' --include=*.md . | grep -v '^./docs/superpowers'` finds nothing), delete both, and commit: `Drop the toolchain bump design and plan docs`.
