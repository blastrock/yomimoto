# Fixed card creator

## Intent

The card creator stops being configurable. Every profile has the same
fixed enhancements and the same fixed fields: today's defaults, plus
Tatoeba on the Term field. The fields that the defaults never show
(Expanded, Collapsed and Hidden Meaning) are deleted. The aim is less
code to carry; the owner uses neither editor.

## Goals

- One fixed declaration of each field's enhancements, in
  `AppModel.populateEnhancements`.
- One fixed declaration of the creator's fields: those shown and those
  in the collapsed section.
- Term gets `TatoebaExampleSentencesEnhancement` as its last button.
- The enhancements editor, the fields editor, and everything that exists
  only for them are deleted.
- `ExpandedMeaningField`, `CollapsedMeaningField` and
  `HiddenMeaningField` are deleted.
- The `anki_mapping` columns `enhancements`, `creator_field_keys` and
  `creator_collapsed_field_keys` are dropped (schema version 4).

## Non-goals

- Profiles keep everything else: their note type, export mapping, tags,
  and the three export switches. The profiles dialog is unchanged, apart
  from no longer setting creator fields or enhancements on a new profile.
- The dictionaries' hidden and collapsed switches stay. They still
  control the lookup screen and the Meaning, Frequency and Pitch Accent
  fields; only the deleted fields used them the other way round.
- The Yomimoto note type (`MainActivity.addDefaultModel`) is unchanged.
- No enhancement class is deleted. Every class stays registered on
  at least one remaining field.
- Auto enhancements, `MediaSource`'s override of the auto image
  enhancement, field locks and the Clear button keep working as they do
  today.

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

The fixed fields follow the same idea: two constant lists of `Field`,
not keys.

## The fixed configuration

### Fields

| Section | Fields, in order |
|---|---|
| Shown | Sentence, Term, Reading, Meaning, Notes, Image, Audio, Audio Sentence |
| Collapsed | Tags, Context, Cloze Before, Cloze Inside, Cloze After, Furigana, Frequency, Pitch Accent |

These 16 are every field left in `globalFields`, so every field is
always active: filled when the creator opens and on instant export.

### Enhancements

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
and Audio Recorder on Audio Sentence, and Sentence Picker on Meaning.
The deleted fields' registrations go with them.

## The note type

The Yomimoto note type keeps its 17 fields, Expanded Meaning and
Collapsed Meaning included, so the note types already in users'
AnkiDroid keep working. `validateSelectedMapping` requires a profile's
export list to have exactly as many entries as its note type has
fields. In `AnkiMapping.defaultMapping`'s export list, those two
entries become `null` (an empty note field) instead of being removed.
The template's sections for them then never render.

This is debt: DEBT.md gets an entry saying the two fields should be
dropped from the note type, its template and the default export list
before 1.0, when breaking existing note types is still acceptable.

## The how, as decided

- `AppModel.enhancements` becomes, per field, an object holding an
  optional auto enhancement and the ordered list of manual ones. All
  callers read it there:
  - the creator page
  - `CardCreatorAction`, `InstantExportAction`, `PlayAudioAction`
  - the image field's Crop button
- The fixed field lists are constants next to `globalFields` in
  `app_model.dart`. `AppModel.activeFields` returns both lists, shown
  first, as it does today.
- Removed from `AnkiMapping`:
  - `enhancements`, `defaultEnhancements`, `autoModeSlotNumber` and the
    four enhancement accessors
  - `creatorFieldKeys`, `creatorCollapsedFieldKeys`,
    `defaultCreatorFieldKeys`, `defaultCreatorCollapsedFieldKeys`,
    `getCreatorFields`, `getCreatorCollapsedFields` and `keysToFields`
- Removed from `AppModel`: `maximumFieldEnhancements`,
  `openCreatorEnhancementsEditor`, `openCreatorFieldsEditor`,
  `setFieldEnhancement`, `removeFieldEnhancement`,
  `removeAutoFieldEnhancement`, `setField` and `removeField`.
- `CreatorPage` only edits cards. The `editEnhancements` and `editFields`
  parameters and every branch that depends on them are removed:
  - the edit buttons
  - the tutorial message
  - the "Edit and Reorder Fields" button
  - the add-field rows
  - the editing titles
  - the Enhancements toolbar button

  The collapsed section is always shown.
- Also removed:
  - `EnhancementsPickerDialogPage` and `FieldPickerDialogPage`
  - the Settings entry "User enhancements"
  - `EnhancementsConverter` and `EnhancementsColumnConverter`
  - the three Meaning variant fields, with their barrel exports and
    their entries in `globalFields`
  - the strings that only these used
- The "no audio enhancements" toast in `PlayAudioAction` is removed: the
  Audio field always has some.
- Schema version 4:
  - drops the three columns
  - replaces each `expanded_meaning`, `collapsed_meaning` or
    `hidden_meaning` entry in a profile's `export_field_keys` with
    `null`, keeping the list's length and order. Without this,
    `keysToFieldsNullable` would fail on an unknown key.

  The version 3 migration (which only rewrote `enhancements`) is
  removed: version 4 drops that column anyway. Its test is replaced with
  a test upgrading from version 3, and the existing tests validate
  against version 4. The schema change comes with a new snapshot in
  `drift_schemas/` and regenerated test helpers.
- My call: `Enhancement.uniqueKey` and the static `key` constants are
  removed if nothing uses them once the slot map is gone. Their only
  purpose was persistence and lookup by key.
- `initialise()` runs once per distinct enhancement instance. Bing and
  JapanesePod101 are both auto and manual, and must not be initialised
  twice.
- DEBT.md gets the note type entry (see The note type).
- CLAUDE.md is updated:
  - the schema history (version 4; version 3's migration is gone)
  - the `Field` row of the registry table (16 fields)
  - the `Enhancement` row (fixed, not per profile)

## Left to the builder

- The name and shape of the per-field enhancements object.
- Whether the Crop button keeps a direct reference to the
  `CropImageEnhancement` instance or finds it in the Image field's list.
