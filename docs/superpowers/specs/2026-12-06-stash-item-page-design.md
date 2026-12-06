# Stash item page remodel — design

## Intent

The stash item page (`StashItemPage`, one stashed word) shows a double
marker before JMdict definitions (`• ◦ wild`): the page prefixes each stored
definition with its own `• `, and the stored plain text already carries the
dictionary's list marker. The page also spreads its actions over a bottom
row and the app bar. Remove the extra dot, and regroup the actions so the
common one is direct and the rest sit in a menu; add a way to see every
definition of the word.

## Goals

- No page-added marker before definitions.
- App bar, left to right after the title:
  1. **Open in dictionary** — the Dictionary tab's icon
     (`Icons.auto_stories_outlined`); opens the lookup popup on the stashed
     term with `appModel.openRecursiveDictionarySearch`.
  2. **Instant export** — as today, coloured when the card is a duplicate.
  3. **⋮ menu** — Jump to word, Card creator, Delete (Delete keeps its
     confirmation). A `PopupMenuButton<VoidCallback>`, as in
     `DictionaryDialogPage` and `ProfilesDialogPage`.
- The bottom action row and the app bar's trash button are removed.
- The date moves to the top of the page, above the term, in the same small
  grey style (`bodySmall`, `unselectedWidgetColor`), as
  "Added on <date>" through a new `stash_added_on` string.

## Non-goals

- Carrying the stashed sentence, book or picture into the popup opened from
  the page: cards made there have no sentence, book or picture, as from the
  Dictionary tab. Maybe later.
- Any change to the stash list page.

## Anti-goal

The popup must never give a card the *wrong* sentence. It cannot: the stash
page is only reachable from the home screen with no book open, and closing a
book (`closeMedia`) clears the reader's sentence, book and picture, so
`CreatorContext.current` gives an empty sentence and no book. Checked on the
emulator after the change, as is "Add to stash" in that popup showing its
"Open a book to stash words" toast.

## Approaches

- **Lookup popup (chosen):** one call to the existing entry point; the
  popup's actions work, without metadata. Simplest.
- Switching to the Dictionary tab: leaves the stash page.
- A popup carrying the stash's `CreatorContext`: more plumbing; deferred
  until it proves worth it.

## Left to the builder

Definitions keep their 4 px gap, one stored definition per block. Menu item
labels reuse `t.stash_jump`, the card creator action's label and
`t.dialog_delete`. Verification is manual, on the emulator.
