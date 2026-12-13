# Toolchain bump: design

## Intent

Bring the build up to date ahead of an eventual Play Store release. This
effort covers the build-only bumps; raising `targetSdk` (32 → 36), the one
step that changes runtime behaviour, comes afterwards on the updated
toolchain so its regressions are easy to attribute. Major Dart package
bumps and Play-readiness work (AAB, `QUERY_ALL_PACKAGES`, 16 KB alignment)
are also later, separate efforts.

## Approaches

- **Everything at once**: one change bumping Flutter, Gradle, AGP, KGP,
  compileSdk and packages. Rejected: a break could come from anywhere.
- **Stepwise, cheapest first** (picked): each step builds, analyses and
  tests clean before the next, so a break has one suspect.

## Steps

1. **Packages within their constraints**: `flutter pub upgrade` on
   Flutter 3.47.7. No `pubspec.yaml` constraint changes beyond what the
   resolver needs; regenerate generated files (Drift, dart_mappable,
   slang) if the newer generators change their output.
2. **Flutter 3.50.3 together with AGP 9.3.1, KGP 2.4.20 and Gradle 9.5.0.**
   They cannot be split: Flutter 3.50's `DependencyVersionChecker` errors on
   AGP below 9.1.1 and on KGP below 2.4.10 while `android.builtInKotlin` is
   off, and warns on Gradle below 9.5.0. The versions are the ones 3.50's
   `flutter create` emits. The same step bumps the Flutter pin in CI and
   `pubspec.yaml`'s `environment`, and deletes `.fvmrc` (stale at 3.44.8,
   unused; `docs/TOOLCHAIN.md` and CI record the version) with its
   `.gitignore` entry.
3. **compileSdk 37**, in `android/app/build.gradle` and the
   `settings.gradle` shim. No dependency needs it since `permission_handler`
   was removed with the audio recorder; it is taken because it is the
   current platform and build-only. *My call:* if AGP 9.3.1 warns that it
   does not support compileSdk 37, stay on 36 and say so.

Small things, folded into the step they belong to:

- `docs/TOOLCHAIN.md`: the versions table, and the note on checking
  `DependencyVersionChecker` thresholds.
- The `targetSdk` comment in `android/app/build.gradle` names the
  `audio_service` foreground-service work; that package is gone.
- The three AGP opt-out flags stay: Flutter 3.50 still only warns about
  plugins applying KGP, and AGP 9.3 still accepts the flags. Re-check
  `DEBT.md`'s entry and update it if any of the plugins it names has moved.

## Verification per step

`flutter analyze` (zero issues), `flutter test`, the manga reader node
tests, the generated-files check as CI runs it, and a release APK build
(`flutter build apk --release --split-per-abi`, with
`ANDROID_HOME=/home/blastrock/android/android-sdk-linux`). Step 2 also
checks the build output for new Flutter/AGP warnings, and R8's `seeds.txt`
per `docs/TOOLCHAIN.md` if an Android dependency changed. Device testing is
the user's, at the end.

## Not in this effort

`targetSdk`, major package bumps (`flutter_riverpod` 3, `slang` 4,
`file_picker` 13, `cached_network_image` 4,
`flutter_widget_from_html_core` 0.18), Material 3, `contextMenuBuilder`,
Play-readiness.
