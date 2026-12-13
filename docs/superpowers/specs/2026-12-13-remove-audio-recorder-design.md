# Remove the audio recorder

## Intent

The card creator's Audio field has an Audio Recorder enhancement: it records
from the microphone into the field. The user wants it removed, together with
the packages that only it uses.

## Goals

- The recorder enhancement and its dialog are gone.
- `record_mp3_plus` and `permission_handler` leave the dependencies (nothing
  else uses them), so the APK no longer asks for the microphone.
- No dead strings, docs or comments refer to the recorder.

## Non-goals

- Audio playback stays: `just_audio` and `audio_session` are used by Forvo,
  ImmersionKit, the audio fields and the play action.
- The other audio enhancements (JapanesePod101, Forvo, Pick Audio) are
  unchanged.

## Constraints

- No schema change: since the fixed card creator, profiles store no
  enhancements and enhancements have no key, so no installed data names the
  recorder.
- `flutter analyze` stays clean, `flutter test` passes, generated files are
  regenerated, not hand-edited.

## Approaches

1. **Remove it, no migration** (picked): nothing persisted refers to the
   recorder any more.
2. Remove it with a schema bump that strips it from the profiles' slots, as
   version 3 did for text segmentation: proposed first, made moot by the
   fixed card creator, which dropped those slots.

## The change

- Delete `lib/src/creator/enhancements/audio_recorder_enhancement.dart` and
  `lib/src/pages/implementations/audio_recorder_page.dart`, their exports in
  `lib/creator.dart` and `lib/pages.dart`, and the registration on
  `AudioField` in `AppModel.populateEnhancements`.
- `pubspec.yaml`: drop `record_mp3_plus` and `permission_handler` (and its
  pin comment); `flutter pub get` updates `pubspec.lock`.
- `docs/TOOLCHAIN.md`: drop the `permission_handler` pin row.
- Strings: drop `dialog_record`, `dialog_stop`, `no_audio_file`
  (`dialog_save` is used elsewhere); regenerate with `dart run slang`.
- `AndroidManifest.xml`: the storage-permission removals stay (other plugins
  still declare them); the comment names the plugins that actually declare
  them now, checked against the merged manifest.
- Builder's call: `PickAudioEnhancement`'s temporary copy folder
  `audioRecorder` becomes `pickAudio`.
