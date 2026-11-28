# Merge the zip libraries into `archive`

## Intent

Three packages read zip files: `archive` (manga import), `async_zip`
(Yomichan dictionaries) and `flutter_archive` (Migaku dictionaries). Keep
`archive` alone. This means fewer dependencies, no native zip code to build,
one less plugin that applies the Kotlin Gradle Plugin itself (the
`builtInKotlin` debt), and a Yomichan read path that can be tested on the
host.

## Measurements

On the Supernote Nomad (RK3566), with the user's JMdict (182 MB uncompressed,
53 banks) and JPDB (48 MB, one bank), in a separate benchmark app:

| | `async_zip` | `archive` 4.7.1 |
|---|---|---|
| JPDB, decompress only | 1.1–1.3 s | 0.42–0.50 s |
| JMdict, decompress only | 4.2 s | 1.5 s |
| JPDB, full import | 58.8 / 59.3 s | 58.2 / 58.5 s |
| JMdict, full import | 163.5 / 168.8 s | 168.2 / 166.1 s |

`archive` inflates through `dart:io`'s zlib on Android. A full import is
almost entirely SQLite, so the two libraries import equally fast.

`ArchiveFile.readBytes()` caches the decompressed bytes on the entry until
the entry is cleared. Read naively, JMdict's banks all stay in memory: the
import ended at about 400 MB RSS against 227 MB for `async_zip`.

## Goals

- Yomichan's title, resource extraction and bank import read the archive
  through `archive`.
- Migaku extraction goes through `archive`.
- `async_zip` and `flutter_archive` leave `pubspec.yaml`, and the notes that
  name them are updated.
- Import memory stays where it is today: one bank decompressed at a time.

- Every zip read is strict. In its default lenient mode, `archive` decodes
  a truncated zip as an empty archive, so the mokuro import also switches
  to `throwOnError: true`: a damaged `.cbz` is refused as `notAnArchive`
  instead of importing with every page missing. Its `_isZip` check becomes
  redundant and goes.

## Non-goals

- Changing the import itself (`importYomichanBanks`, the SQL, progress).
- Changing the mokuro import beyond strict decoding.

## Approaches

1. **`archive` for everything (chosen).** It is faster, pure Dart and already
   a dependency.
2. Keep `async_zip` for Yomichan and replace only `flutter_archive`. This is
   no faster, keeps a native plugin, and keeps two zip libraries.
3. `async_zip` for everything. It needs its native library, so nothing using
   it can run in host tests, and the mokuro import moved to `archive` for
   exactly that reason.

## Design

- **Yomichan** (`yomichan_dictionary_format.dart`): open with
  `InputFileStream` + `ZipDecoder().decodeStream`, as `mokuro_import.dart`
  does.
  - Title: find `index.json`.
  - Resources: stream each entry to its target file without holding it in
    memory, keeping `yomichanResourcePath`'s filtering.
  - Banks: the `read` closure decompresses the entry and clears its cache
    before returning, so only the bank being imported is in memory.
  - Close the input on every path.
- **Migaku** (`migaku_dictionary_format.dart`): `extractFileToDisk` with
  `throwOnError: true`, so a damaged entry fails the import rather than
  being skipped. Entries leading outside the directory are refused by
  `archive`.
- **Cleanup:**
  - Remove both packages.
  - Reword the `archive` comment in `pubspec.yaml`.
  - Update `docs/TOOLCHAIN.md` and `DEBT.md`: `flutter_archive` no longer
    applies KGP, and `flutter_image_compress_common` remains.
  - Fix the `minSdk` comment in `android/settings.gradle`: drop `async_zip`
    and check whether any plugin still needs the floor; keep the shim either
    way.
  - Update CLAUDE.md if it describes the zip reading.
- **Tests:** a host test that builds a small Yomichan zip and runs the
  title, resource and bank paths through the real archive code.

## Left to the builder

- Which `archive` calls stream an entry to disk and clear an entry's cache.
- Whether the Migaku extraction stays inside `compute`, as it is now.
