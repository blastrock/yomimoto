# Skip Novels Already in the Library — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Importing novels skips books whose title is already in ttu's library, reading only their title, and the app lists the skipped titles at the end.

**Architecture:** The ttu fork (`../ebook-reader-lite`) gains a title-only reader sharing the title rules with its loaders; its `importBooks` host command checks titles before loading and returns `{ imported, skipped }`. The app parses that reply and shows a summary dialog when anything was skipped. Protocol 5 → 6, fork release v4.4.0.

**Tech Stack:** Fork: TypeScript, SvelteKit, `@zip.js/zip.js`, `fast-xml-parser`, Playwright. App: Dart/Flutter, slang.

**Spec:** `docs/superpowers/specs/2026-12-05-ttu-import-skip-design.md`

## Global Constraints

- Novels only; the manga import is not touched. The picker and the `+` popup are unchanged.
- Identity: exact title equality against the `data` store's `title` index. No normalisation.
- Titles are chosen exactly as the loaders choose them; the loaders and the title reader share the code that chooses.
- Within one import, the first file with a title wins; later ones are skipped.
- A file whose title cannot be read goes to `importData` unchanged; a failed import behaves as today.
- Summary dialog only when `skipped` is not empty.
- `PROTOCOL_VERSION` (fork, `host-bridge.ts`) and `TtuBridge.protocolVersion` (app) both become **6**.
- Fork release tag **v4.4.0** (protocol changes are minor releases). Tag locally; the user pushes. Never push.
- Fork commits use its conventional style (`feat(host): …`); app commits plain imperative, with the session's attribution lines. jj: `jj describe -m …` then `jj new`.
- App conventions: British spelling, `///` docs on every public member, `flutter analyze` with zero issues, new strings in `lib/i18n/strings.i18n.json` then `dart run slang`, no `dart format` on existing files.
- Fork checks: `pnpm eslint .` from the fork root; `pnpm build` then `pnpm test:e2e` in `apps/web`.

## Review Focus

1. An EPUB with no `dc:title`: the title is the file name, extension included, and a second import skips it. (Task 1 test.)
2. A `dc:title` with attributes, or several `dc:title`: the first usable one, as `loadEpub` picks it. (Task 1 tests.)
3. A batch mixing known and new books: only the new are loaded, both lists are right. (Task 1 test.)
4. A damaged file in the batch: the import still fails as today rather than silently skipping. (Task 1 test.)
5. A long skipped list: the dialog scrolls instead of overflowing. (Task 3, manual.)

---

### Task 1: Fork — `importBooks` skips known titles

All paths relative to `../ebook-reader-lite/apps/web/`.

**Files:**
- Modify: `src/lib/functions/file-loaders/epub/extract-epub.ts` (extract the container → OPF reading)
- Create: `src/lib/functions/file-loaders/epub/epub-title.ts`
- Modify: `src/lib/functions/file-loaders/epub/load-epub.ts:42-49` (use `epubTitle`)
- Create: `src/lib/functions/file-loaders/htmlz/htmlz-title.ts`
- Modify: `src/lib/functions/file-loaders/htmlz/load-htmlz.ts:22-31` (use `htmlzTitle`)
- Modify: `src/lib/functions/file-loaders/txt/load-txt.ts:16` (use `txtTitle`)
- Create: `src/lib/functions/file-loaders/read-book-title.ts`
- Modify: `src/lib/host/host-library.ts` (`importBooks`)
- Modify: `src/lib/host/host-bridge.ts:11` (`PROTOCOL_VERSION = 6`)
- Modify: `e2e/fixture-book.ts` (small fixture builders)
- Create: `e2e/import.spec.ts`
- Modify: fork root `CLAUDE.md:54` (the `host-library.ts` row: `importBooks` skips titles already stored and returns `{ imported, skipped }`)

**Interfaces:**
- Produces (fork, internal):
  - `readEpubPackage(fileMap: Record<string, Entry>): Promise<{ contents: EpubContent | EpubOPFContent; contentOpfFilename: string; contentsXml: string }>` exported from `extract-epub.ts`; `extractEpub` uses it. Same `XMLParser({ ignoreAttributes: false })`.
  - `epubTitle(contents: EpubContent | EpubOPFContent, fallback: string): string` — the `dc:title` loop moved out of `loadEpub`.
  - `htmlzTitle(metadataOpf: string, fallback: string): string` — `new XMLParser()` (defaults, as `loadHtmlz`), `package.metadata['dc:title']` if truthy.
  - `txtTitle(name: string): string` exported from `load-txt.ts` — `name.replace(/\.txt$/, '')`.
  - `readBookTitle(file: File): Promise<string>` (default export) — dispatch exactly as `replicator.ts` does: `name.endsWith('.epub')` → EPUB; `name.endsWith('.txt')` → TXT; otherwise HTMLZ. EPUB/HTMLZ open a `ZipReader` and read only `META-INF/container.xml` + the OPF, or only `metadata.opf` (`''` when absent), then close the reader.
- Produces (protocol): `importBooks({ urls })` resolves to `{ imported: string[]; skipped: string[] }`, titles in pick order. `imported` holds the title of each file handed to `importData` (its file name when the title could not be read).

- [ ] **Step 1: Add fixture builders to `e2e/fixture-book.ts`**

`buildTinyEpub(metadataTitles: string): Promise<Buffer>` — a one-chapter EPUB whose OPF `<metadata>` contains `metadataTitles` verbatim (raw XML, e.g. `'<dc:title id="t">題</dc:title>'`, or `''` for none). `buildHtmlz(title: string): Promise<Buffer>` — `index.html`, `style.css`, and `metadata.opf` with `<package><metadata><dc:title>${title}</dc:title></metadata></package>`. Reuse the existing `ZipWriter` setup.

- [ ] **Step 2: Write the failing tests in `e2e/import.spec.ts`**

Each test runs on `/host.html` with `installRecordingHost` and `collectPageErrors` (empty at the end), as `peek.spec.ts` does. Serve generated files with `page.route('/gen/<name>', route => route.fulfill({ body }))`. A helper `importUrls(page, urls)` calls `window.ttuHost.importBooks({ urls })` and returns its result; `titleCount(page, title)` counts `listBooks` entries with that title.

```ts
test('skips a book already in the library and keeps its bookmark', …)
// ensureFixtureBook → id; openBook, turnPages(3), press KeyB; bookmark = readBookmark(id)
// result = importUrls([`/${FIXTURE_BOOK}`])
expect(result).toEqual({ imported: [], skipped: [FIXTURE_TITLE] });
expect(await titleCount(page, FIXTURE_TITLE)).toBe(1);
expect(await readBookmark(page, id)).toEqual(bookmark);

test('imports new books and skips known ones in the same batch', …)
// fixture book present; /gen/new.epub = buildTinyEpub('<dc:title>新しい本</dc:title>')
expect(await importUrls(page, [`/${FIXTURE_BOOK}`, '/gen/new.epub']))
  .toEqual({ imported: ['新しい本'], skipped: [FIXTURE_TITLE] });

test('skips the later of two files with the same title', …)
// /gen/a.epub and /gen/b.epub both buildTinyEpub('<dc:title>重複の本</dc:title>')
expect(await importUrls(page, ['/gen/a.epub', '/gen/b.epub']))
  .toEqual({ imported: ['重複の本'], skipped: ['重複の本'] });
expect(await titleCount(page, '重複の本')).toBe(1);

// Round trips: first import imports [T], second skips [T], one book titled T.
test('reads a title with attributes', …)       // '<dc:title id="t" xml:lang="ja">属性の本</dc:title>', T = '属性の本'
test('reads the first of several titles', …)   // '<dc:title>第一</dc:title><dc:title>第二</dc:title>', T = '第一'
test('falls back to the file name', …)         // '' served as /gen/無題.epub, T = '無題.epub'
test('reads an HTMLZ title', …)                // buildHtmlz('HTMLZの本') at /gen/book.htmlz, T = 'HTMLZの本'
test('reads a TXT title from its name', …)     // '本文です。' at /gen/テキスト.txt, T = 'テキスト'

test('still fails on a damaged file', …)
// /gen/broken.epub = 'not a zip'
await expect(importUrls(page, ['/gen/broken.epub'])).rejects.toThrow();
```

URL-encode non-ASCII names in the URLs, as the app does; `importBooks` decodes them.

- [ ] **Step 3: Run them to see them fail**

Run (in `apps/web`): `pnpm build && pnpm test:e2e e2e/import.spec.ts`
Expected: the skip tests FAIL (`importBooks` resolves `undefined`); "still fails on a damaged file" may already pass.

- [ ] **Step 4: Move the title rules into `epubTitle`, `htmlzTitle`, `txtTitle` and `readEpubPackage`; the loaders call them**

Pure moves: `loadEpub`, `loadHtmlz`, `loadTxt` and `extractEpub` behave exactly as before.

- [ ] **Step 5: Implement `readBookTitle` and the new `importBooks`**

`importBooks` fetches the files as now, then for each in order: `readBookTitle` (on throw, no title: the file goes to `importData`); skip when the title is in `seen` or `(await database.db).getKeyFromIndex('data', 'title', title) !== undefined`; else add to `seen`. Call `importData` only when some file remains; throw on its error as now. Set `PROTOCOL_VERSION = 6`. Update the fork `CLAUDE.md` row.

- [ ] **Step 6: Run the e2e suite and lint**

Run: `pnpm build && pnpm test:e2e` (in `apps/web`), then `pnpm eslint .` (fork root)
Expected: all e2e tests PASS (the existing peek, positions, context and theme specs included); eslint clean.

- [ ] **Step 7: Commit (fork)**

```bash
cd ../ebook-reader-lite && jj describe -m "feat(host): skip books already in the library on import" && jj new
```

### Task 2: App — the bridge returns the import result

**Files:**
- Modify: `lib/src/media/sources/ttu_bridge.dart` (`TtuImportResult`, `importBooks`, `protocolVersion = 6`)
- Test: `test/media/ttu_bridge_test.dart`

**Interfaces:**
- Produces: `class TtuImportResult { TtuImportResult.fromJson(Map<String, dynamic> json); final List<String> imported; final List<String> skipped; }` in `ttu_bridge.dart`; `Future<TtuImportResult> TtuBridge.importBooks(List<String> urls, {required Duration timeout})`.

- [ ] **Step 1: Write the failing tests**

```dart
group('TtuImportResult', () {
  test('reads imported and skipped titles', () {
    TtuImportResult result = TtuImportResult.fromJson({
      'imported': ['新しい本'],
      'skipped': ['試験の本', '重複の本'],
    });
    expect(result.imported, ['新しい本']);
    expect(result.skipped, ['試験の本', '重複の本']);
  });

  test('defaults missing lists to empty', () {
    TtuImportResult result = TtuImportResult.fromJson({});
    expect(result.imported, isEmpty);
    expect(result.skipped, isEmpty);
  });
});
```

Update the existing protocol-version tests if they hard-code 5.

- [ ] **Step 2: Run to see them fail**

Run: `flutter test test/media/ttu_bridge_test.dart`
Expected: FAIL, `TtuImportResult` undefined.

- [ ] **Step 3: Implement `TtuImportResult` and the new `importBooks`; set `protocolVersion = 6`**

`importBooks` maps the `_call` result with `Map<String, dynamic>.from(… as Map)`, as `listBooks` does; a null reply reads as `{}`.

- [ ] **Step 4: Run the tests and analyzer**

Run: `flutter test test/media/ttu_bridge_test.dart && flutter analyze`
Expected: PASS; `No issues found!`

- [ ] **Step 5: Commit**

`jj describe -m "Read the ttu import's imported and skipped titles"` (with attribution lines), `jj new`.

### Task 3: App — the summary dialog

**Files:**
- Modify: `lib/src/media/sources/reader_ttu_source.dart:173-240` (`importBooks`, new `showImportSummary`)
- Modify: `lib/i18n/strings.i18n.json` (after `ttu_importing`), regenerate `lib/i18n/strings.g.dart`
- Modify: `CLAUDE.md` (Reader internals → ttu, the "Import, delete and Refresh" paragraph: one sentence that importing skips a book whose title is already in the library and lists the skipped titles)

**Interfaces:**
- Consumes: `TtuImportResult`, `Future<TtuImportResult> TtuBridge.importBooks(...)` (Task 2).
- Produces: `Future<void> showImportSummary({required BuildContext context, required TtuImportResult result})` on `ReaderTtuSource`.

- [ ] **Step 1: Add the strings and run `dart run slang`**

```json
"ttu_import_finished": "Import finished",
"ttu_import_imported_count": "Imported: $n",
"ttu_import_skipped_heading": "Already in your library, skipped:",
```

- [ ] **Step 2: Implement**

The `runWithProgress` task returns the `TtuImportResult` (still running `syncLibrary` in its `finally`). Afterwards, when the result is non-null, `skipped` is not empty and `context.mounted`, call `showImportSummary`: an `AlertDialog` titled `t.ttu_import_finished`, content a `SingleChildScrollView` holding the count line, the heading, then one `Text` per skipped title; a single `TextButton` `t.dialog_close`. Colours from the theme only.

- [ ] **Step 3: Analyze and test**

Run: `flutter analyze && flutter test`
Expected: `No issues found!`; all tests pass.

- [ ] **Step 4: Commit**

`jj describe -m "Skip novels already in the library on import"` (with attribution lines), `jj new`.

### Task 4: Device check, release and pin

- [ ] **Step 1: Build against the local fork and check on the emulator**

Run: `tool/fetch_ttu.sh --local ../ebook-reader-lite`, then build and install (`ANDROID_HOME=/home/blastrock/android/android-sdk-linux`). Check: import two EPUBs → no dialog; import those two plus a new one → the new one appears, the dialog says "Imported: 1" and lists the two; reading positions of the two unchanged; a pick of ~30 known books gives a dialog that scrolls.

- [ ] **Step 2: Tag the fork release**

In `../ebook-reader-lite`: tag the Task 1 commit `v4.4.0` (jj/git tag, locally). Ask the user to push the commit and the tag; wait until they confirm the release is published.

- [ ] **Step 3: Pin it**

Run: `tool/fetch_ttu.sh --update v4.4.0`
Expected: `tool/ttu.lock` names v4.4.0. Commit: `jj describe -m "Pin ebook-reader-lite v4.4.0"` (with attribution lines), `jj new`.

### Task 5: Clean up

- [ ] **Step 1: Delete the design and this plan**

Remove `docs/superpowers/specs/2026-12-05-ttu-import-skip-design.md` and `docs/superpowers/plans/2026-12-05-ttu-import-skip.md`; check nothing links to them (`grep -rn ttu-import-skip .`). Commit: `jj describe -m "Delete the ttu import skip design and plan"` (with attribution lines), `jj new`.
