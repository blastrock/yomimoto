# Combined Stash Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A list of every stashed word from every book, oldest first, opened from the home app bar, from which cards are made as from a book's stash.

**Architecture:** `AppStore` gains a query returning every stash item paired with its book. `StashPage` works on such pairs: given a book it pairs that book's items with it (today's page, unchanged); given none it shows the combined list. A home app bar button opens it.

**Tech Stack:** Flutter, Drift over raw `sqlite3` reads, slang.

**Spec:** `docs/superpowers/specs/2026-12-05-combined-stash-design.md`

## Global Constraints

- The per-book stash page behaves exactly as today (reading order, its book's title as subtitle).
- Combined order: `date_added`, then `id`, ascending (oldest first).
- No de-duplication: the same word from two books appears twice.
- Nothing changes after a card is made; deletion is by hand only.
- Import barrels (`package:yuuna/media.dart`, …), never `lib/src/` files.
- Every public member gets a `///` doc comment (`public_member_api_docs`).
- British spelling; format new code by hand to match the file (no `dart format`).
- `flutter analyze` reports no issues, infos included.
- Commit with `jj describe -m "…"` then `jj new`; message ends with:
  ```
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  Claude-Session: https://claude.ai/code/session_01HHbqLLbiwyTcAwHoz2BYz1
  ```

## Review Focus

1. The same word stashed from two books: two rows, each opening with its own book (Jump goes to the right book). Test in Task 1.
2. A book the user renamed: the combined row shows the override title, not the original. Test in Task 1.
3. Items added at the same instant: stable order by id. Test in Task 1.
4. Deleting from `StashItemPage` or by selection in the combined list: the list reloads without the deleted rows. Manual check in Task 2.
5. A manga stash item in the combined list: Jump opens the manga reader at its page. Manual check in Task 2.

---

### Task 1: Combined stash query

**Files:**
- Modify: `lib/src/media/stash_item.dart` (add the typedef)
- Modify: `lib/src/database/app_store.dart` (after `stashItems`)
- Modify: `lib/src/models/app_model.dart:1829-1831` (beside `getStashItems`)
- Test: `test/database/app_store_test.dart` (`stash` group)

**Interfaces:**
- Produces:
  - `typedef BookStashItem = ({StashItem item, MediaItem mediaItem});` in `stash_item.dart`, documented as a stash item with the book it was stashed from.
  - `List<BookStashItem> AppStore.allStashItems()`: every stash item, ordered by `date_added, id`, each with its `MediaItem` (override title loaded).
  - `List<BookStashItem> AppModel.getAllStashItems() => _store.allStashItems();`

- [ ] **Step 1: Write the failing tests**

Give the `_stash` helper an optional `DateTime? dateAdded` (default stays `DateTime(2026, 10, 14)`). In the `stash` group add:

```dart
test('allStashItems come oldest first across books, each with its book',
    () async {
  MediaItem other = _book('b.html?id=2', title: 'Other');
  await store.putMediaItem(other);
  await store.putStashItem(
      _stash(book.id!, term: '新', dateAdded: DateTime(2026, 11, 2)));
  await store.putStashItem(
      _stash(other.id!, term: '古', dateAdded: DateTime(2026, 11, 1)));

  List<BookStashItem> items = store.allStashItems();
  expect(items.map((entry) => entry.item.term), ['古', '新']);
  expect(items.map((entry) => entry.mediaItem.title), ['Other', 'Book']);
});

test('allStashItems keep a word stashed from two books twice', () async {
  MediaItem other = _book('b.html?id=2', title: 'Other');
  await store.putMediaItem(other);
  await store.putStashItem(_stash(book.id!));
  await store.putStashItem(_stash(other.id!));

  expect(store.allStashItems().map((entry) => entry.mediaItem.id),
      [book.id, other.id]);
});

test('allStashItems order items added together by id', () async {
  await store.putStashItem(_stash(book.id!, term: '一'));
  await store.putStashItem(_stash(book.id!, term: '二'));

  expect(store.allStashItems().map((entry) => entry.item.term), ['一', '二']);
});

test('allStashItems load the book\'s override title', () async {
  await store.setMediaItemOverrideTitle(book.id!, 'Mine');
  await store.putStashItem(_stash(book.id!));

  expect(store.allStashItems().single.mediaItem.overrideTitle, 'Mine');
});

test('allStashItems is empty with no stash', () {
  expect(store.allStashItems(), isEmpty);
});
```

- [ ] **Step 2: Run them to see them fail**

Run: `flutter test test/database/app_store_test.dart`
Expected: compilation failure, `allStashItems` and `BookStashItem` not defined.

- [ ] **Step 3: Implement the typedef, `AppStore.allStashItems()` and `AppModel.getAllStashItems()`**

Two `_select` reads rather than a join (the tables share column names): the stash items `ORDER BY date_added, id`, and `SELECT * FROM media_item WHERE id IN (SELECT media_item_id FROM stash_item)` mapped by id; pair each item with its book. The foreign key guarantees every item has one.

- [ ] **Step 4: Run the tests to see them pass**

Run: `flutter test test/database/app_store_test.dart`
Expected: all pass.

- [ ] **Step 5: Analyze**

Run: `flutter analyze`
Expected: `No issues found!`

- [ ] **Step 6: Commit**

`jj describe -m "Query every book's stash, oldest first"` (with the trailer), then `jj new`.

---

### Task 2: The combined stash page and its button

**Files:**
- Modify: `lib/src/pages/implementations/stash_page.dart`
- Modify: `lib/src/pages/implementations/home_page.dart:185-190`
- Modify: `lib/i18n/strings.i18n.json` (after `"stash"`), regenerate `lib/i18n/strings.g.dart`
- Modify: `CLAUDE.md` (the stash paragraph under Reader internals → ttu)

**Interfaces:**
- Consumes: `BookStashItem`, `AppModel.getAllStashItems()`, existing `AppModel.getStashItems(MediaItem)`.
- Produces: `StashPage({MediaItem? item, Key? key})`; `item == null` means every book.

- [ ] **Step 1: Add the string and regenerate**

Add `"stash_all_books": "All books"` after `"stash"` in `strings.i18n.json`, then run `dart run slang`.
Expected: `strings.g.dart` gains `stash_all_books`.

- [ ] **Step 2: Make `StashPage` work on `BookStashItem`s with an optional book**

- `item` becomes `final MediaItem? item;`, no longer `required`; its doc says null shows every book's stash.
- `_items` becomes `List<BookStashItem>`, loaded by one private `_load()` used by `initState` and `_reload`: with a book, `getStashItems(book)` each paired with that book; without, `getAllStashItems()`.
- Selection keys stay the stash item ids (`entry.item.id!`).
- `_open` passes `entry.item` and `entry.mediaItem` to `StashItemPage`.
- App bar subtitle: `widget.item?.title ?? t.stash_all_books`.
- `buildTile(BookStashItem entry)`: unchanged with a book. Without one, `isThreeLine: true` and the subtitle is a `Column` (start-aligned, `mainAxisSize: min`) of the definitions line and the book line (`entry.mediaItem.overrideTitle ?? entry.mediaItem.title`), each one line with ellipsis.

- [ ] **Step 3: Add the home app bar button**

In `home_page.dart`, `buildActions()` returns `[buildStashButton(), buildCreatorButton(), buildSettingsButton()]`. `buildStashButton()` is a `JidoujishoIconButton` with `tooltip: t.stash`, `icon: Icons.bookmarks_outlined`, pushing `MaterialPageRoute<void>(builder: (context) => const StashPage())`, like `buildSettingsButton`.

- [ ] **Step 4: Update CLAUDE.md**

In the stash paragraph, after "shown by `StashPage` / `StashItemPage` from the library's long-press dialog", add that the home app bar's stash button opens `StashPage` without a book: every book's stash, oldest first, each item with its book's title.

- [ ] **Step 5: Analyze and test**

Run: `flutter analyze && flutter test`
Expected: `No issues found!`, all tests pass.

- [ ] **Step 6: Manual device check (the user)**

Report to the user what to check: stash words from two books (one novel, one manga) including the same word in both; the home bar button lists them oldest first with each book's title; a renamed book shows its new name; opening the manga item and tapping Jump opens the manga at its page; deleting an item from its page, and two by long-press selection, removes them from the list; a book's own stash is unchanged.

- [ ] **Step 7: Commit**

`jj describe -m "Show every book's stash from the home app bar"` (with the trailer), then `jj new`.

---

### Task 3: Remove the design documents

Once the user has checked the feature on a device:

- [ ] **Step 1:** Delete `docs/superpowers/specs/2026-12-05-combined-stash-design.md` and `docs/superpowers/plans/2026-12-05-combined-stash.md`; check that nothing refers to them (`grep -rn "combined-stash" --exclude-dir=.git .`).
- [ ] **Step 2:** `jj describe -m "Delete the combined stash design and plan"` (with the trailer), then `jj new`.
