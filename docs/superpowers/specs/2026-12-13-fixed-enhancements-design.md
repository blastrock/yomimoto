# Fixed enhancements

## Intent

Enhancements stop being configurable. Every profile has the same,
fixed set: today's defaults, plus Tatoeba on the Term field. The aim
is less code to carry; the owner does not use the editor.

## Goals

- One fixed declaration of each field's enhancements, in
  `AppModel.populateEnhancements`.
- Term gets `TatoebaExampleSentencesEnhancement` as its last button.
- The enhancement editor and everything that exists only for it is
  deleted.
- The `anki_mapping.enhancements` column is dropped (schema version 4).

## Non-goals

- Field configuration (which fields the creator shows, their order,
  export mapping) is unchanged. `CreatorPage`'s edit-fields mode stays.
- No enhancement class is deleted. Every class stays registered on
  at least one field.
- Auto enhancements and `MediaSource`'s override of the auto image
  enhancement keep working as they do today.

## Approaches

- **A. Make the slot map static.** `AnkiMapping.defaultEnhancements`
  becomes the configuration and the accessors read it. This is the
  smallest diff, but it keeps two lists that must agree (the registry
  and a slot map that names entries by key), plus the slot numbers and
  the `-1` auto convention.
- **B. The registry is the configuration (chosen).**
  `populateEnhancements` declares, for each field, its auto enhancement
  and its manual enhancements in button order. That map is the whole
  configuration. Chosen because it removes the most code and leaves
  nothing to fall out of sync.
- (Dropped) Each `Field` declares its own enhancements: this spreads the
  configuration over 19 files, and the enhancements take their field as
  a constructor argument.

## The fixed configuration

Clear Field comes first on every field. Fields not listed have only
Clear Field.

| Field | Auto | Manual, in order |
|---|---|---|
| Sentence | none | Clear, Sentence Picker |
| Term | none | Clear, Search Dictionary, Massif, ImmersionKit, Tatoeba |
| Image | Bing | Clear, Bing, Camera, Pick Image, Crop |
| Audio | JapanesePod101 | Clear, JapanesePod101, Forvo, Pick Audio, Audio Recorder |
| Tags | none | Clear, Save Tags |

Compared with the current defaults, the only differences are Tatoeba
and the Sentence field's empty slot 1, which disappears. These
registrations are dropped because they were never defaults: Pick Audio
and Audio Recorder on Audio Sentence, and Sentence Picker on Meaning,
Collapsed, Expanded and Hidden Meaning.

## The how, as decided

- `AppModel.enhancements` becomes, per field, an object holding an
  optional auto enhancement and the ordered list of manual ones. All
  callers read it there:
  - the creator page
  - `CardCreatorAction`, `InstantExportAction`, `PlayAudioAction`
  - the image field's Crop button
- Removed from `AnkiMapping`: `enhancements`, `defaultEnhancements`,
  `autoModeSlotNumber` and the four enhancement accessors.
- Removed from `AppModel`: `maximumFieldEnhancements`,
  `openCreatorEnhancementsEditor`, `setFieldEnhancement`,
  `removeFieldEnhancement` and `removeAutoFieldEnhancement`.
- Removed from `CreatorPage`: the edit-enhancements mode (the
  `editEnhancements` parameter, its edit buttons, its info text) and the
  Enhancements button.
- Also removed:
  - `EnhancementsPickerDialogPage`
  - the Settings entry "User enhancements"
  - `EnhancementsConverter` and `EnhancementsColumnConverter`
  - the strings that only these used
- The "no audio enhancements" toast in `PlayAudioAction` is removed: the
  Audio field always has some.
- Schema version 4 drops the `enhancements` column
  (`ALTER TABLE anki_mapping DROP COLUMN enhancements`). It comes with a
  new snapshot in `drift_schemas/`, regenerated test helpers, and a
  migration test from version 3 in `test/database/schema_test.dart`.
  Tests that read the column are updated.
- My call: `Enhancement.uniqueKey` and the static `key` constants are
  removed if nothing uses them once the slot map is gone. Their only
  purpose was persistence and lookup by key.
- `initialise()` runs once per distinct enhancement instance. Bing and
  JapanesePod101 are both auto and manual, and must not be initialised
  twice.
- CLAUDE.md is updated: the schema history (version 4), and the
  `Enhancement` row of the registry table (fixed, not per profile).

## Left to the builder

- The name and shape of the per-field object.
- Whether the Crop button keeps a direct reference to the
  `CropImageEnhancement` instance or finds it in the Image field's list.
