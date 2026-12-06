# Stash Item Page Remodel Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Drop the stash item page's extra definition marker, move its
actions into the app bar (open in dictionary, instant export, ⋮ menu) and
show "Added on …" at the top.

**Architecture:** One page, `StashItemPage`, rebuilt in place; two new i18n
strings. No model or database change.

**Tech Stack:** Flutter, slang.

**Spec:** `docs/superpowers/specs/2026-12-06-stash-item-page-design.md`

## Global Constraints

- `flutter analyze` reports no issues, infos included.
- No colour literals; colours from `theme`.
- Format by hand to match the file (do not run `dart format` on it).
- Strings through slang: edit `lib/i18n/strings.i18n.json`, run
  `dart run slang`, commit `lib/i18n/strings.g.dart`.

## Review Focus

- Opening the dictionary from the page, then making a card there: the
  sentence is empty and no book is set — never another book's sentence.
- "Add to stash" in that popup: shows "Open a book to stash words".
- Jump to word, then back: the page still works, and the popup opened
  afterwards still has an empty sentence.
- Instant export from the app bar: the icon turns to the duplicate colour
  after export, as before.
- Delete from the menu: confirmation, then the page closes; Cancel keeps it.

No unit test can cover these (the page touches `AppModel`); each is a
manual check in Task 1's verification.

---

### Task 1: Remodel the stash item page

**Files:**
- Modify: `lib/i18n/strings.i18n.json` (next to `stash_jump`)
- Regenerate: `lib/i18n/strings.g.dart`
- Modify: `lib/src/pages/implementations/stash_item_page.dart`

**Interfaces:**
- Consumes: `appModel.openRecursiveDictionarySearch({required String searchTerm})`,
  existing `_jump`, `_export`, `_openCreator`, `_delete`, `_duplicateColour`.
- Produces: strings `t.stash_added_on(date: String)` and
  `t.stash_open_dictionary`.

- [ ] **Step 1: Add the strings**

```json
"stash_open_dictionary": "Open in dictionary",
"stash_added_on": "Added on $date",
```

Run: `dart run slang` — Expected: `strings.g.dart` regenerated, with
`stash_added_on({required Object date})`.

- [ ] **Step 2: Rebuild the page**

In `stash_item_page.dart`:
- Add `Future<void> _openDictionary()` calling
  `appModelNoUpdate.openRecursiveDictionarySearch(searchTerm: item.term)`,
  then `_refreshDuplicateColour()` (a card may have been made there).
- App bar `actions`, in order:
  1. `IconButton` `Icons.auto_stories_outlined`, tooltip
     `t.stash_open_dictionary`, `onPressed: _openDictionary`.
  2. The instant export `FutureBuilder<Color?>`/`IconButton` moved from
     `buildActions`, unchanged.
  3. `PopupMenuButton<VoidCallback>` (`Icons.more_vert`, tooltip
     `t.show_options`, `onSelected: (action) => action()`) with three
     `PopupMenuItem<VoidCallback>`, each a row of icon + label:
     `Icons.menu_book` / `t.stash_jump` / `_jump`;
     `_cardCreator.icon` / `_cardCreator.label` / `_openCreator`;
     `Icons.delete_outline` / `t.dialog_delete` / `_delete`.
- Remove the old delete `IconButton`, `buildActions()` and its call; the
  body becomes `SafeArea(child: buildDetails())`.
- In `buildDetails`, move the date `Text` to the first child, as
  `t.stash_added_on(date: intl.DateFormat.yMMMd().add_Hm().format(item.dateAdded))`,
  same style, followed by `SizedBox(height: Spacing.small)`; remove the
  trailing spacer and date.
- Definitions: `SelectableText(definition)` (no `• `), padding unchanged.
- Update the class doc comment to name the app bar actions.

- [ ] **Step 3: Analyse**

Run: `flutter analyze` — Expected: `No issues found!`

- [ ] **Step 4: Verify on the emulator**

Run: `flutter run` (debug, emulator), open a stashed word from the home
app bar's stash button. Expected:
- "Added on <date>" above the term, small and grey; `◦ wild` with no `•`.
- App bar: dictionary icon, instant export, ⋮ (Jump to word, Card
  Creator, Delete).
- Each Review Focus line behaves as stated (for the sentence check, open
  Card Creator from the dictionary popup and look at the Sentence field).

- [ ] **Step 5: Commit**

```bash
jj describe -m "Remodel the stash item page's actions and date"
jj new
```

### Task 2: Remove the design docs

- [ ] **Step 1:** Delete `docs/superpowers/specs/2026-12-06-stash-item-page-design.md`
  and `docs/superpowers/plans/2026-12-06-stash-item-page.md`; check nothing
  refers to them (`grep -rn 2026-12-06-stash .`).
- [ ] **Step 2: Commit**

```bash
jj describe -m "Remove the stash item page remodel design and plan"
jj new
```
