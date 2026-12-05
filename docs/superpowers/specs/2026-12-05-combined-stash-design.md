# Combined stash: design

## Intent

Each book has its own stash, reachable only from that book's long-press
dialog. To make cards from stashed words, the user wants one list of every
stashed word from every book, novels and manga alike, so that the cards can
be made in one sitting instead of book by book.

## Goals

- One list holding every stash item, oldest first (the order they were
  added), so working through a backlog starts where it left off.
- Opening a word works exactly as from a book's stash: `StashItemPage`, with
  that word's own sentence and book, so Jump, Instant Export and Card Creator
  behave as they do today.
- Long-press selection and deletion work as in the per-book list.

## Non-goals

- No change to what happens after a card is made: the word stays in the
  stash, as today, and the user deletes it by hand.
- No de-duplication: a word stashed from three books appears three times.
- No change to the per-book stash.
- No grouping, filtering or searching.

## Approaches

- **A. Extend `StashPage` with an optional book (picked).** With a book it is
  today's page; without one it is the combined list. Selection, deletion,
  placeholder and opening are shared, at the cost of a few branches.
- **B. A separate page.** Simpler on its own, but duplicates the selection
  and deletion logic, which would then have to be kept in step by hand.
- **C. A shared list widget under two thin pages.** Tidiest, but more
  scaffolding than two variants of one list need.

The user picked A.

## Design

- **Entry point:** an icon button in the home app bar, beside Card Creator
  and Settings (the combined list belongs to neither library tab). Tooltip
  `t.stash`. It pushes `StashPage` with no book. *(My call.)*
- **`StashPage`:** `item` becomes nullable (`MediaItem?`). When null:
  - the app bar subtitle reads a new string, "All books", instead of the
    book's title;
  - items load from the new combined query, oldest first;
  - each tile shows the book's title on a third line (`isThreeLine`), so the
    sentence's source is visible;
  - opening an item passes that item's own book to `StashItemPage`.
  With a book, the page is unchanged.
- **Data:** a new `AppStore` query returning every stash item with the
  `MediaItem` it belongs to, ordered by `date_added, id`, exposed through
  `AppModel` like `getStashItems`. Its shape (a record list, a join, or
  loading the referenced media items separately) is left to the builder.
  The query gets a database test in `test/database/`, like the existing
  stash queries.
- **Strings:** one new slang string for the "All books" subtitle; the
  existing empty-stash placeholder fits the combined list as is.
- **CLAUDE.md:** the stash paragraph says the stash is shown "from the
  library's long-press dialog"; add that the home app bar opens the combined
  list.

## Left to the builder

The exact icon, the record shape of the combined query, and the tile's
layout details.
