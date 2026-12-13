# Fixed Card Creator Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make the card creator's enhancements and fields fixed for every profile, add Tatoeba to Term, and delete the Expanded/Collapsed/Hidden Meaning fields.

**Architecture:** `AppModel.populateEnhancements` becomes the whole enhancement configuration (`Map<Field, FieldEnhancements>`). Two constant field lists next to `globalFields` become the creator's layout. Everything that edited or stored either per profile is deleted, and schema version 4 drops the three `anki_mapping` columns.

**Tech Stack:** Flutter/Dart, Drift over sqlite3, slang.

**Spec:** `docs/superpowers/specs/2026-12-13-fixed-enhancements-design.md`

## Global Constraints

- CLAUDE.md applies: import barrels only, `public_member_api_docs`, British spelling, format new code by hand (no `dart format` on existing files), `flutter analyze` with no issues (infos included), and committed generated files.
- Do not rename upstream identifiers (`yuuna`, `Jidoujisho*`).
- The Yomimoto note type in `MainActivity.java` is not touched.
- Commits: `jj describe -m "<message>"` then `jj new`, with the message ending in the two attribution lines:
  `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` and
  `Claude-Session: https://claude.ai/code/session_01HHbqLKf7ogjgL6dwXYBzdh`.
  Never move bookmarks or push.
- Regeneration after any Drift or string change:
  `dart run build_runner build --delete-conflicting-outputs`,
  `dart run drift_dev schema dump lib/src/database/app_database.dart drift_schemas/`,
  `dart run drift_dev schema generate drift_schemas/ test/database/generated/`,
  `dart run slang`.

## Review Focus

1. **An existing install on schema 3 with a custom profile** that maps `expanded_meaning` in its export list: after upgrade, opening the creator must not throw. Each such key becomes `null`, and the list keeps its length so `profileFieldMatchesCardTypeCount` still passes. This is covered by the Task 2 migration test.
2. **Creating a new profile** on an upgraded install: the insert must not name a dropped column. Covered by the existing `app_store_test` profile tests, which run against the version 4 schema.
3. **Startup initialisation** with Bing and JapanesePod101 in both the auto slot and the manual list: each is initialised once. `Enhancement.initialise` already guards with `_initialised`, so iterating both is harmless, but iterate the distinct instances anyway (Task 1, Step 3).
4. **Opening the creator from a manga page** (`overridesAutoImage`): it must still use the media image, falling back to Bing only when there are no images. Check this on a device (Task 3).
5. **Play Audio quick action:** it must still try JapanesePod101, then Forvo, then the other audio enhancements, in that order. Check this on a device (Task 3).

---

### Task 1: Fixed enhancements

**Files:**
- Create: `lib/src/creator/field_enhancements.dart` (+ export line in `lib/creator.dart`)
- Modify: `lib/src/models/app_model.dart` (`populateEnhancements`, `enhancements`, the startup initialise loop, delete `maximumFieldEnhancements`, `openCreatorEnhancementsEditor`, `setFieldEnhancement`, `removeFieldEnhancement`, `removeAutoFieldEnhancement`, the `editEnhancements:` arguments)
- Modify: `lib/src/creator/anki_mapping.dart` (delete `enhancements`, `defaultEnhancements`, `autoModeSlotNumber` and the four enhancement accessors, plus the `copyWith` parameter)
- Modify: `lib/src/pages/implementations/creator_page.dart` (delete `editEnhancements` and all its branches, `buildAutoEnhancementEditButton`, `buildManualEnhancementEditButton(s)`, `buildManageEnhancementsButton`; manual buttons iterate `FieldEnhancements.manual`)
- Modify: `lib/src/creator/actions/card_creator_action.dart`, `instant_export_action.dart`, `play_audio_action.dart` (read `appModel.enhancements[field]!.auto` / `.manual`; drop the `no_audio_enhancements` toast)
- Modify: `lib/src/creator/fields/image_field.dart:161` (the Crop lookup)
- Modify: `lib/src/pages/implementations/settings_page.dart:162-166` (delete the "User enhancements" action)
- Modify: `lib/src/pages/implementations/profiles_dialog_page.dart:93` (drop `enhancements:`)
- Modify: `lib/src/creator/enhancement.dart`, `audio_enhancement.dart`, `image_enhancement.dart` and every file in `lib/src/creator/enhancements/` (delete `uniqueKey` and the static `key`)
- Delete: `lib/src/pages/implementations/enhancements_picker_dialog_page.dart` (+ its line in `lib/pages.dart`), `lib/src/utils/converters/enhancements_converter.dart` (+ its line in `lib/utils.dart`)
- Modify: `lib/src/database/tables.dart` (delete `enhancements`), `converters.dart` (delete `EnhancementsColumnConverter`), `app_store.dart:402`, `app_database.dart` (version 4)
- Modify: `lib/i18n/strings.i18n.json` (delete keys used only by the removed code: at least `enhancements`, `options_enhancements`, `creator_exporting_as_enhancements_editing`, `info_enhancements`, `no_more_available_enhancements`, `assign_auto_enhancement`, `assign_manual_enhancement`, `remove_enhancement`, `no_audio_enhancements`. Grep each one before deleting it.)
- Test: `test/database/schema_test.dart`, `test/database/app_store_test.dart`, `test/database/app_database_test.dart`
- Generated: `drift_schemas/drift_schema_v4.json`, `test/database/generated/schema_v4.dart`, `schema.dart`, `app_database.g.dart`, `strings.g.dart`

**Interfaces:**
- Produces: `class FieldEnhancements { FieldEnhancements({this.auto, required this.manual}); final Enhancement? auto; final List<Enhancement> manual; }`, plus `late final Map<Field, FieldEnhancements> enhancements` on `AppModel`, with an entry for every field in `globalFields`.
- Produces: `AppDatabase.schemaVersion == 4`, whose `from < 4` step drops `anki_mapping.enhancements`.

- [ ] **Step 1: Update the schema tests for version 4**

In `test/database/schema_test.dart`:
- Rename the first test to "...matches the version 4 snapshot", using `startAt(4)` and `migrateAndValidate(db, 4)`.
- In the version 1 test, `migrateAndValidate(db, 4)`.
- Replace the "upgrading from version 2 removes the text segmentation enhancement" test with:

```dart
test('upgrading from version 3 drops the enhancements column', () async {
  SchemaVerifier verifier = SchemaVerifier(GeneratedHelper());
  InitializedSchema schema = await verifier.schemaAt(3);
  schema.rawDatabase.execute('''
    INSERT INTO anki_mapping (id, label, model, "order", export_field_keys,
      creator_field_keys, creator_collapsed_field_keys, tags, enhancements)
    VALUES (1, 'a', 'm', 0, '["term"]', '[]', '[]', '[]',
      '{"image":{"-1":"bing_images"}}');
  ''');
  AppDatabase db = AppDatabase(schema.newConnection());
  addTearDown(db.close);

  await verifier.migrateAndValidate(db, 4);

  expect(await db.select(db.ankiMappings).map((r) => r.label).get(), ['a']);
});
```

In `app_store_test.dart`, delete the `standard.enhancements` expectation. In `app_database_test.dart`, delete the `EnhancementsColumnConverter` round-trip.

- [ ] **Step 2: Run them to see them fail**

Run: `flutter test test/database/schema_test.dart`
Expected: FAIL. There is no version 4 schema (`GeneratedHelper` has no 4).

- [ ] **Step 3: Implement**

- **Schema:** set `schemaVersion` to 4. Delete the `from < 3` block, since version 4 drops the only column it rewrote. Add:
  `if (from < 4) { await customStatement('ALTER TABLE anki_mapping DROP COLUMN enhancements'); }`
  Update the class and `migration` doc comments: version 3 now has no step of its own, and version 4 is fixed creator enhancements.
- **Registry:** `populateEnhancements` declares the table in the spec ("The fixed configuration › Enhancements") as `Map<Field, FieldEnhancements>`.
  - Every field in `globalFields` gets an entry. Fields not in the table get `manual: [ClearFieldEnhancement(field: f)]`.
  - Image and Audio reuse one instance for both auto and manual: create `BingImagesSearchEnhancement()` and `JapanesePod101AudioEnhancement()` once each.
  - Term's manual list ends with `TatoebaExampleSentencesEnhancement()`.
  - The three Meaning variants keep a Clear-only entry until Task 2.
- **Startup:** initialise `{for (final e in enhancements.values) ...[if (e.auto != null) e.auto!, ...e.manual]}.toSet()`.
- **Crop button:** `appModel.enhancements[ImageField.instance]!.manual.whereType<CropImageEnhancement>().single`.
- **Creator manual buttons:** one `JidoujishoIconButton` per entry of `manual`, in order. The existing code reverses slot order for display: keep the displayed order Clear-last-to-the-right as it is today, which means building the list from `manual` reversed.

Delete everything listed under Files. Then run the regeneration commands from Global Constraints.

- [ ] **Step 4: Run the checks**

Run: `flutter test` and `flutter analyze`
Expected: all tests pass; `No issues found!`.
Also run `git status --short drift_schemas test/database/generated` and expect `drift_schema_v4.json` and `schema_v4.dart` to have been added.

- [ ] **Step 5: Commit**

Message: `Fix the card creator's enhancements`, with a body saying Tatoeba is added to Term and the column is dropped in version 4.

---

### Task 2: Fixed creator fields, without the Meaning variants

**Files:**
- Modify: `lib/src/models/app_model.dart`:
  - remove the three variants from `globalFields`
  - add `creatorShownFields` and `creatorCollapsedFields`
  - `activeFields` returns `[...creatorShownFields, ...creatorCollapsedFields]`
  - delete `openCreatorFieldsEditor`, `setField`, `removeField` and the `editFields:` argument
  - delete the variants' `populateEnhancements` entries
- Modify: `lib/src/creator/anki_mapping.dart`:
  - delete `creatorFieldKeys`, `creatorCollapsedFieldKeys`, `defaultCreatorFieldKeys`, `defaultCreatorCollapsedFieldKeys`, `getCreatorFields`, `getCreatorCollapsedFields` and `keysToFields`, plus their constructor and `copyWith` parameters
  - in `defaultMapping`, replace `ExpandedMeaningField.key` and `CollapsedMeaningField.key` with `null`
- Modify: `lib/src/pages/implementations/creator_page.dart`:
  - delete `editFields`, `isCardEditing` (always true now) and every branch that depended on them: `buildTutorialMessage`, `buildEditFieldsButton`, `buildRemoveFieldButton`, `buildAddFieldButton`, `buildAddTextField`, the read-only `TextFormField` branch, and the editing titles
  - `buildTextFields` and `buildCollapsedTextFields` read the two constants
  - `buildExpandablePanel` no longer checks for an empty collapsed list
- Modify: `lib/src/pages/implementations/profiles_dialog_page.dart:88-90`, `lib/src/database/tables.dart`, `app_store.dart:399-400`, `app_database.dart`
- Delete: `lib/src/creator/fields/expanded_meaning_field.dart`, `collapsed_meaning_field.dart`, `hidden_meaning_field.dart` (+ `lib/creator.dart` lines 48-50), and `lib/src/pages/implementations/field_picker_dialog_page.dart` (+ its line in `lib/pages.dart`)
- Modify: `lib/i18n/strings.i18n.json`. Delete keys used only by the removed code: at least `info_fields`, `edit_fields`, `add_field`, `add_field_hint` and `creator_exporting_as_fields_editing`. Grep each one before deleting it.
- Modify: `DEBT.md` (new entry)
- Test: `test/database/schema_test.dart`, `test/database/app_store_test.dart`, Create `test/creator/anki_mapping_test.dart`, Create `test/models/creator_fields_test.dart`

**Interfaces:**
- Consumes: `FieldEnhancements`, `AppModel.enhancements` (Task 1).
- Produces: top-level `final List<Field> creatorShownFields` and `final List<Field> creatorCollapsedFields` in `app_model.dart`, in the spec's order ("The fixed configuration › Fields").

- [ ] **Step 1: Write the failing tests**

`test/models/creator_fields_test.dart`:

```dart
test('the creator shows every field once, in the fixed order', () {
  expect(creatorShownFields, [
    SentenceField.instance, TermField.instance, ReadingField.instance,
    MeaningField.instance, NotesField.instance, ImageField.instance,
    AudioField.instance, AudioSentenceField.instance,
  ]);
  expect(creatorCollapsedFields, [
    TagsField.instance, ContextField.instance, ClozeBeforeField.instance,
    ClozeInsideField.instance, ClozeAfterField.instance,
    FuriganaField.instance, FrequencyField.instance,
    PitchAccentField.instance,
  ]);
  expect({...creatorShownFields, ...creatorCollapsedFields},
      globalFields.toSet());
  expect(globalFields, hasLength(16));
});
```

`test/creator/anki_mapping_test.dart`:

```dart
test('the default profile leaves the two removed meaning fields empty', () {
  AnkiMapping mapping = AnkiMapping.defaultMapping(order: 0);
  expect(mapping.exportFieldKeys, hasLength(17));
  expect(mapping.exportFieldKeys[7], MeaningField.key);
  expect(mapping.exportFieldKeys[8], isNull);
  expect(mapping.exportFieldKeys[9], isNull);
  expect(mapping.exportFieldKeys[10], NotesField.key);
  expect(mapping.getExportFields()[8], isNull);
});
```

In `schema_test.dart`, extend the version 3 test:
- Give the inserted row `export_field_keys` of
  `'["term","expanded_meaning",null,"collapsed_meaning","hidden_meaning","notes"]'`.
- Rename the test to "upgrading from version 3 drops the per-profile creator columns and empties removed fields".
- After migrating, add:

```dart
expect(await db.select(db.ankiMappings).map((r) => r.exportFieldKeys).get(), [
  ['term', null, null, null, null, 'notes'],
]);
```

In `app_store_test.dart`, delete the `standard.creatorFieldKeys` expectation.

- [ ] **Step 2: Run them to see them fail**

Run: `flutter test test/models/creator_fields_test.dart test/creator/anki_mapping_test.dart test/database/schema_test.dart`
Expected: FAIL. `creatorShownFields` is undefined, and the export keys still name the removed fields.

- [ ] **Step 3: Implement**

The `from < 4` step also does the following. The order matters: rewrite the keys before dropping the columns.

```sql
UPDATE anki_mapping SET export_field_keys = (
  SELECT json_group_array(CASE WHEN value IN
    ('expanded_meaning', 'collapsed_meaning', 'hidden_meaning')
    THEN NULL ELSE value END)
  FROM json_each(anki_mapping.export_field_keys))
```

Then add `ALTER TABLE anki_mapping DROP COLUMN creator_field_keys` and `... DROP COLUMN creator_collapsed_field_keys`. Update the version 4 doc comment.

The `DEBT.md` entry goes at the end, titled "The Yomimoto note type keeps two dead meaning fields". It says:
- the note type in `MainActivity.java` still has "Expanded Meaning" and "Collapsed Meaning", and its template renders them
- the default export list maps them to `null` so the note types already in AnkiDroid keep matching `profileFieldMatchesCardTypeCount`
- **To pay it off** before 1.0: remove both from the note type, its template and `AnkiMapping.defaultMapping`'s export list

Delete everything listed under Files. Then run the regeneration commands. Re-dumping overwrites `drift_schema_v4.json`, which is intended because version 4 has not shipped.

- [ ] **Step 4: Run the checks**

Run: `flutter test` and `flutter analyze`
Expected: all pass; `No issues found!`.

- [ ] **Step 5: Commit**

Message: `Fix the card creator's fields`, with a body saying the three Meaning variants are deleted and the note type is unchanged (see DEBT.md).

---

### Task 3: Documentation and device check

**Files:**
- Modify: `CLAUDE.md`:
  - the `Field` registry row: 16 creator fields, shown and collapsed in fixed lists
  - the `Enhancement` row: fixed per field in `populateEnhancements`, not per profile
  - the Persistence paragraph: schema version 4. Version 3's migration is gone, and version 4 drops the per-profile creator columns and empties export slots that named the removed fields.
  - make sure no line names a removed class, and none links to `docs/superpowers/`
- Delete: `docs/superpowers/specs/2026-12-13-fixed-enhancements-design.md` and `docs/superpowers/plans/2026-12-13-fixed-card-creator.md`, in the commit that ends the feature, after the device check.

- [ ] **Step 1: Update CLAUDE.md, then check for leftover names**

Run: `grep -rnE "editEnhancements|editFields|EnhancementsPicker|FieldPicker|ExpandedMeaning|CollapsedMeaning|HiddenMeaning|defaultEnhancements|autoModeSlotNumber" lib test CLAUDE.md`
Expected: no output.

- [ ] **Step 2: Device check (the user)**

Build with `flutter build apk --release --split-per-abi`, install the APK over the existing install, and have the user confirm the following:
- **Upgrade:** the app opens on an install already on schema 3, and the Standard profile exports.
- **Novel card:** the creator shows the 8 + 8 fields with no edit buttons. Image and audio fill in automatically. Term has five buttons ending in Tatoeba, and Tatoeba returns sentences.
- **Manga card:** the image is the page.
- **Quick actions:** Play Audio plays, and Instant Export creates a note.
- **Settings:** there is no "User enhancements" entry.

- [ ] **Step 3: Commit**

Message: `Document the fixed card creator`. Then, once the user confirms the device check, delete the two docs in their own commit: `Remove the fixed card creator design and plan`.
