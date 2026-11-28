# Merge the Zip Libraries Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Read Yomichan and Migaku dictionaries through `archive`, remove
`async_zip` and `flutter_archive`, and make every zip read refuse damaged
archives, the manga import included.

**Architecture:** A shared helper opens a zip file with `archive`'s
`InputFileStream` and `ZipDecoder` in strict mode, so a damaged archive
throws instead of decoding partly. Yomichan reads its title, its resources
and its banks through the helper. Each bank's cached bytes are freed once
read. Migaku extracts through the helper, in an isolate.

**Tech Stack:** Dart/Flutter, `archive` 4.x (locked at 4.7.1), `sqlite3`,
`flutter_test`.

**Spec:** `docs/superpowers/specs/2026-11-28-merge-zip-libraries-design.md`

## Global Constraints

- No new dependency. `archive` stays at `^4.0.9`.
- Import barrels (`package:yuuna/dictionary.dart`), never `lib/src/` files.
- Every public member gets a `///` doc comment (`public_member_api_docs`).
- Format new code by hand to match the file. Do not run `dart format` on
  existing files.
- Use British spelling (`initialise`, `recognise`).
- `flutter analyze` reports no issues, infos included, and `flutter test`
  passes.
- Never install on the Supernote (`SN078C10030901`): it holds the user's
  `org.kaqui.yomimoto`. Device checks use `emulator-5554`.
- Commit each task with `jj describe -m "..."` then `jj new`. The message
  ends with the two attribution lines:
  `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` and
  `Claude-Session: https://claude.ai/code/session_01HHbqLMKcc8LY7Cr2qfiuQw`.

## Review Focus

1. **A truncated or corrupt archive** must fail the import. In its default
   lenient mode, `archive` decodes a zip whose end is cut off as an *empty*
   archive (checked against 4.7.1). Today that turns a damaged `.cbz` with
   a separate `.mokuro` into a volume with every page missing. Covered by
   tests in Tasks 1, 2 and 3.
2. **A picked file that is not a zip** must fail with an error, not produce
   an empty dictionary. Covered in Task 2.
3. **Directory entries** (`img/`) in a Yomichan archive must not be written
   as files. That would block `img/a.png`. Covered in Task 2.
4. **Memory:** every bank's decompressed bytes are released as soon as the
   bank has been read. Otherwise JMdict holds about 180 MB through the
   import. Covered in Task 2.
5. **A Migaku entry leading outside the directory** (`../x.json`) must not
   be written outside it. Covered in Task 3.

---

### Task 1: Refuse damaged manga archives

**Files:**
- Modify: `lib/src/media/sources/mokuro_import.dart:97-110` and `:191-205`.
- Test: `test/media/mokuro_import_test.dart` (extend).

**Interfaces:** no signature changes. A damaged archive raises the existing
`MokuroImportException(MokuroImportError.notAnArchive, ...)`.

- [ ] **Step 1: Write the failing test**

Next to the existing `notAnArchive` test (around line 179), add
`'refuses a truncated archive'`. Build a volume archive with the file's own
helpers, picked with a separate `.mokuro` file (the case that imports a
blank volume today). Rewrite the archive without its last 22 bytes, then
`expect(() => import(path, ...), failsWith(MokuroImportError.notAnArchive))`.
Also assert that the volumes directory holds no `.importing` staging
directory and no volume directory afterwards.

- [ ] **Step 2: Run the test and check that it fails**

Run: `flutter test test/media/mokuro_import_test.dart`
Expected: the new test fails, because the import succeeds with every page
missing.

- [ ] **Step 3: Decode strictly, and drop `_isZip`**

- Call `ZipDecoder().decodeStream(input, throwOnError: true)` inside the
  existing `try`/`catch`, which already maps errors to `notAnArchive`.
- Delete `_isZip` and the early check that calls it. Strict decoding refuses
  a non-zip file itself, and the existing `notAnArchive` test pins that.

- [ ] **Step 4: Run the tests and check that they pass**

Run: `flutter test test/media/`
Expected: all pass.

- [ ] **Step 5: Commit**

Message: `Refuse damaged manga archives`.

### Task 2: Yomichan through `archive`

**Files:**
- Modify: `lib/src/dictionary/dictionary_utils.dart`: add `readZipArchive`.
- Modify: `lib/src/dictionary/formats/yomichan_dictionary_format.dart:1-15`
  (imports) and `:157-226` (`readYomichanTitle`, `extractYomichanResources`,
  `importDataYomichanFormat`).
- Test: `test/dictionary/formats/yomichan_dictionary_format_test.dart`
  (extend).

**Interfaces:**
- Produces:
  - `T readZipArchive<T>(String archivePath, T Function(Archive archive) read)`
    in `dictionary_utils.dart`. It opens `InputFileStream(archivePath)`,
    decodes with `ZipDecoder().decodeStream(input, throwOnError: true)`,
    returns `read(archive)`, and closes the input in `finally`. Task 3
    uses it.
  - `List<YomichanBank> yomichanBanksOf(Archive archive)` in
    `yomichan_dictionary_format.dart`. It returns the entries where
    `isFile && isYomichanBank(name)`. Each bank's `read` calls
    `readBytes()!`, then `clear()` on the entry, then returns the bytes.
- Unchanged signatures: `readYomichanTitle(String)`,
  `extractYomichanResources(PrepareDirectoryParams)` and
  `importDataYomichanFormat({...})`.

- [ ] **Step 1: Write the failing tests**

In the test file, add a helper:

```dart
String writeZip(Directory dir, Map<String, List<int>?> files)
```

It writes `dir/d.zip` with `ZipEncoder`. A `null` value adds
`ArchiveFile.directory(name)`. Each test uses a temp directory and deletes
it in `tearDown`. For a `PrepareDirectoryParams`, pass
`sendPort: ReceivePort().sendPort` (closed in tear-down), `databasePath: ''`,
`dictionaryFormat: YomichanFormat.instance`.

Add a group `'reading the archive'` with these tests:

- `'readYomichanTitle returns the trimmed title'`: `index.json` holds
  `{"title": "  JMdict  ", "format": 3, "revision": "1"}`, so
  `expect(readYomichanTitle(zip), 'JMdict')`.
- `'readYomichanTitle fails on a file that is not a zip'`: the file holds
  `'not a zip'`, so `expect(() => readYomichanTitle(path), throwsA(anything))`.
- `'extractYomichanResources writes the resources and nothing else'`: the
  archive holds `index.json`, `term_bank_1.json`, `kanji_meta_bank_1.json`,
  the directory `img/` (null), `img/a.png` = `[1, 2, 3]` and
  `sub/term_bank_1.json` = `'[]'`. Afterwards the sorted relative paths of
  the files under the resource directory are exactly
  `['img/a.png', 'sub/term_bank_1.json']`, and `img/a.png`'s bytes are
  `[1, 2, 3]`.
- `'importDataYomichanFormat imports the banks of the archive'`: the
  archive holds `index.json` and `term_bank_1.json` =
  `'[["猫","ねこ","","",0,["cat"],1,""]]'`. Use `openTestDatabase()` and
  `insertTestDictionary` from `test/database/test_database.dart`, with a
  `PrepareDictionaryParams` whose `file` is the zip. Then
  `countRows(raw, 'heading') == 1` and `countRows(raw, 'entry') == 1`.
- `'yomichanBanksOf frees each bank once read'`: decode the archive in
  memory with `ZipDecoder().decodeBytes`. For each bank:
  `utf8.decode(bank.read())` equals its contents, and afterwards
  `archive.find(bank.name)!.rawContent` is `isNull`.
- `'a truncated archive fails the import'`: write a valid archive, rewrite
  the file without its last 22 bytes (the end-of-central-directory record),
  and `expect(() => importDataYomichanFormat(...), throwsA(isA<ArchiveException>()))`.

- [ ] **Step 2: Run the tests and check that they fail**

Run: `flutter test test/dictionary/formats/yomichan_dictionary_format_test.dart`
Expected: a compile error, because `yomichanBanksOf` does not exist. The
other tests may already pass on `async_zip`, except the truncated-archive
one, which expects `ArchiveException`.

- [ ] **Step 3: Implement `readZipArchive` and move the three Yomichan
  functions onto it**

- Title: `archive.find('index.json')`. If it is missing, throw a
  `FormatException` naming the missing file.
- Resources: skip entries that are not `isFile`, then apply
  `yomichanResourcePath`. Write with `OutputFileStream(target)`,
  `entry.writeContent(output)` and `output.closeSync()`, which streams
  without caching. Keep the progress `send` exactly as it is.
- Import: `banks: yomichanBanksOf(archive)`.
- Drop the `async_zip` import and add `package:archive/archive.dart`.

- [ ] **Step 4: Run the tests and check that they pass**

Run: `flutter test test/dictionary/ test/database/`
Expected: all pass.

- [ ] **Step 5: Commit**

Message: `Read Yomichan dictionaries through archive`.

### Task 3: Migaku through `archive`

**Files:**
- Modify: `lib/src/dictionary/formats/migaku_dictionary_format.dart:1-47`.
- Test: `test/dictionary/formats/migaku_dictionary_format_test.dart`
  (create).

**Interfaces:**
- Consumes: `readZipArchive` from Task 2.
- Produces:
  - `void extractMigakuArchive(PrepareDirectoryParams params)`, top level.
    It calls `readZipArchive(params.file.path, ...)` with
    `extractArchiveToDiskSync(archive, params.resourceDirectory.path, throwOnError: true)`
    from `package:archive/archive_io.dart`.
  - `prepareDirectoryMigakuFormat(params)` becomes
    `compute(extractMigakuArchive, params)`, as Yomichan's does. Its doc
    comment matches Yomichan's ("in an isolate of its own, through
    `compute`").

- [ ] **Step 1: Write the failing tests**

Use the same zip helper and parameters as Task 2, with
`dictionaryFormat: MigakuFormat.instance`.

- `'extracts the files of the archive'`: an archive with `bank.json` =
  `'[]'` gives `resources/bank.json` with contents `'[]'`.
- `'writes nothing outside the directory'`: an archive with `../evil.json`
  and `bank.json`. Call `extractMigakuArchive` inside
  `try {} on ArchiveException {}`, since either refusing or throwing is
  acceptable. Then `File('${resources.parent.path}/evil.json').existsSync()`
  is false.
- `'a truncated archive fails'`: truncate as in Task 2, then
  `throwsA(isA<ArchiveException>())`.

- [ ] **Step 2: Run the tests and check that they fail**

Run: `flutter test test/dictionary/formats/migaku_dictionary_format_test.dart`
Expected: a compile error, because `extractMigakuArchive` does not exist.

- [ ] **Step 3: Implement `extractMigakuArchive` and route
  `prepareDirectoryMigakuFormat` through `compute`**

Drop the `flutter_archive` import.

- [ ] **Step 4: Run the tests and check that they pass**

Run: `flutter test test/dictionary/`
Expected: all pass, including `dictionary_utils_test.dart`'s Migaku
deposit tests.

- [ ] **Step 5: Commit**

Message: `Extract Migaku dictionaries through archive`.

### Task 4: Remove the packages and update the notes

**Files:**
- Modify: `pubspec.yaml`. Remove `async_zip` and `flutter_archive`.
  Replace the comment above `archive` with one saying that it reads every
  zip the app imports (manga volumes, Yomichan and Migaku dictionaries), is
  pure Dart so the imports run in host tests, and inflates through
  `dart:io`'s zlib.
- Modify: `pubspec.lock`, through `flutter pub get`.
- Modify: `docs/TOOLCHAIN.md:49`. Only `flutter_image_compress_common` still
  applies KGP itself.
- Modify: `DEBT.md:20`. Leave only `flutter_image_compress_common` in the
  `builtInKotlin` pay-off line.
- Modify: `android/settings.gradle:61-64`. Reword the `minSdk` comment
  without `async_zip`. First check which plugins still declare a `minSdk`
  below 24 (`grep -rn minSdk ~/.pub-cache/hosted/pub.dev/<plugin>/android/build.gradle*`
  for the plugins in `.flutter-plugins-dependencies`). If none do, say the
  floor is a guard for future plugins. Keep the shim either way.
- Check: `grep -rn "async_zip\|flutter_archive" --exclude-dir=build --exclude-dir=.dart_tool .`
  shows only `docs/superpowers/`.

- [ ] **Step 1: Make the edits above, then run `flutter pub get`**

- [ ] **Step 2: Run the CI gates**

Run: `dart run build_runner build --delete-conflicting-outputs && git status --short`
Expected: no generated file changes.
Run: `flutter analyze`
Expected: `No issues found!`
Run: `flutter test`
Expected: all pass.
Run: `ANDROID_HOME=/home/blastrock/android/android-sdk-linux flutter build apk --debug`
Expected: the build succeeds. Flutter's warning that lists plugins applying
KGP no longer names `flutter_archive`.

- [ ] **Step 3: Check on the emulator (`emulator-5554` only)**

Install the debug APK on the emulator. Push JPDB with
`adb -s emulator-5554 push /tmp/claude-1000/-home-blastrock-work-yomimoto/ebc13251-65d6-4612-abb0-5fb12fb8d9af/scratchpad/dicts/jpdb.zip /sdcard/Download/`.
If that copy is gone, pull it again from
the Supernote, read-only. Import it from the Dictionary tab. It imports,
and a lookup of 猫 shows a JPDB frequency. Then delete it from the
dictionary dialog.

- [ ] **Step 4: Commit**

Message: `Drop async_zip and flutter_archive`.

- [ ] **Step 5: Delete this plan and its design in a final commit**

Message: `Delete the zip library merge design and plan`. Nothing else may
refer to them.
