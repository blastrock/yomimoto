# Skip novels already in the library on import

## Intent

The user re-imports their whole novel library regularly, to pick up new
books. Books already in the library must be left alone, not replaced, and
the import must say at the end which ones it skipped.

Today ttu's importer upserts by title: a book whose title is already stored
is replaced in place (same id, bookmark kept), silently.

## Scope

- Novels (ttu) only. The manga import, file and catalog, is untouched.
- The import UX is unchanged: the same `+` popup, the same multi-file system
  picker. No folder import.
- There is no replace path any more: to replace a book, delete it, then
  import it.

## Identity

A book is "already in the library" when its **title** equals, exactly, the
title of a book in ttu's IndexedDB (the `data` store's `title` index, the key
ttu's own upsert uses). The title is chosen as ttu's loaders choose it:

- EPUB: the first usable `dc:title` of the OPF named by
  `META-INF/container.xml`, else the file name.
- HTMLZ: the first usable `dc:title` of its `metadata.opf`, else the file
  name.
- TXT: the file name without `.txt`.

Two picked files with the same title in one import: the first is imported,
the later ones skipped.

## Approaches

1. **Title-only check in the fork before loading** (chosen). A new function
   reads just the title (zip index, `container.xml`, the OPF; nothing for
   TXT). `importBooks` checks each file's title against the database and the
   batch, and hands only new files to `importData`. A skipped book costs two
   small XML reads, not a full parse.
2. Full parse, skip at save time. Same result, but every known book is
   loaded fully (all manifest items, HTML generation) only to be dropped.
   Rejected: the import is meant to be repeated over a mostly known library.
3. Check in the app, by file name. Rejected: a different key from ttu's;
   file names often differ from titles, so it misses duplicates and invents
   false ones.

## Design

### Fork (`ebook-reader-lite`)

- A title reader beside the loaders (`functions/file-loaders/`), taking a
  `File` and returning its title by the rules above.
- The `dc:title` choice (the loop now in `loadEpub`, and `loadHtmlz`'s
  equivalent) moves into a helper shared by the loaders and the title
  reader, so the two cannot disagree.
- `importBooks` (`host/host-library.ts`): read each file's title; skip it
  when the title is in the `title` index or earlier in the batch; pass the
  rest to `importData` as now. It returns
  `{ imported: string[], skipped: string[] }`, titles in pick order.
- If the title cannot be read (a damaged file), the file goes to
  `importData` as now, which reports the error as it does today.
- `PROTOCOL_VERSION` bumped (the command's reply changes shape).
- An e2e case: import the fixture EPUB twice; the second import reports it
  skipped and the library still holds one book, its bookmark kept.

### App

- `TtuBridge.importBooks` returns the result (`imported`, `skipped`);
  `TtuBridge.protocolVersion` bumped with the fork's.
- `ReaderTtuSource.importBooks`: after the import and `syncLibrary`, when
  `skipped` is not empty, a dialog: how many books were imported, then the
  skipped titles, listed as "already in your library". When nothing was
  skipped, nothing changes from today (no dialog).
- A failed import keeps today's behaviour (the error, then `syncLibrary`).
- New strings in `strings.i18n.json`, `dart run slang`.
- The fork gets a new release tag; `tool/ttu.lock` pins it
  (`tool/fetch_ttu.sh --update <tag>`).

## Calls made here (not discussed)

- Exact title match, no normalisation (case, whitespace): it is ttu's key.
- Duplicates inside one pick: first wins.
- Summary dialog only when something was skipped.
- The skipped list in the dialog shows titles, not file names.
