# Replacing material_floating_search_bar_2

## Intent

Remove `vendor/material_floating_search_bar_2` (about 3,100 lines, unmaintained
upstream) and stop depending on it. Small behaviour changes are acceptable; a
1:1 copy is not the goal.

## Goals, non-goals

- Goal: the package is gone from `pubspec.yaml` and `vendor/`; the app keeps
  the same screens, the same look and the same open/close flow.
- Non-goal: redesigning the dictionary search, or any e-ink tuning (no new
  animations either: today's transitions are all `Duration.zero`).

## Approaches

- **Own widget built on Flutter's `SearchBar` (chosen).** `SearchBar` is the
  text field (a normal widget, nestable anywhere); the open/closed state, the
  body shown under the bar and the progress line are ours. Flutter maintains
  the field, we own a small layout.
- **`SearchAnchor`.** Its search view is always a pushed `PopupRoute`
  (full-screen on phones) with a fixed, non-configurable open animation. It
  fits the dictionary tab, but not the recursive dictionary page, which *is*
  an open search: that page would still need the inline version, so two
  different mechanisms for one saving.
- **Back to the hosted package.** Still unmaintained; misses the point.

## The design

Three call sites today:

1. **Novels and Manga tabs** (`BaseTabPage.buildFloatingSearchBar`): no
   search at all. Replaced by a plain header row: the source's icon, its
   `sourceName` as the title, and the `getActions` buttons. Not tappable. The
   tap-cancelling logic in `BaseTabPage.onFocusChanged`, and
   `MediaSource.implementsSearch` / `onSearchBarTap` (no source uses them),
   are removed.
2. **Dictionary tab** (`HomeDictionaryPage`): a real search bar, closed by
   default. Tap opens and focuses it; the back action, system back (a
   `PopScope` while open) and re-tapping the tab (`HomePage.switchTab`) close
   it. Closing clears the query, so the closed bar always shows the hint.
   While open, the body (search history, results, or a placeholder) replaces
   the dictionary history. Selecting a history term unfocuses the field but
   keeps the bar open.
3. **Recursive dictionary page**: the same widget, opened from the start;
   closing it pops the page.

Kept as today: square corners, no elevation, `searchBarBackground`, 48 px bar
height (the history pages' hard-coded top padding stays valid), the progress
line under the bar while searching, debounced `onQueryChanged`, `onSubmitted`
on the keyboard's search key, and leading/trailing buttons that show only
when open or only when closed (now an `if` at each site instead of
`FloatingSearchBarAction`'s `showIfOpened` / `showIfClosed`).

`HomeTab.floatingSearchBarController` becomes our own controller exposing what
callers use: `query` (get/set), `isOpen`, `open()`, `close()`, `clear()`, and
a listenable for the query (the search/clear button rebuilds on it).

Accepted behaviour changes:

- The animated search-to-clear icon (`SearchToClear`) becomes a plain swap
  between two icons.
- `SearchBar`'s tap ripple stays.
- The Novels/Manga header no longer reacts to taps.
- Tapping blank space around a placeholder no longer closes the search
  (today it falls through to the package's backdrop).
- Autocorrect is Flutter's default (on, as today) and no longer settable.

## Left to the builder

File and class names (the widget goes in `lib/src/utils/components/` as a
`jidoujisho_*.dart`, per convention), how the controller and widget split
their state, and whether the header row is its own widget. Remove
`searchBarBackdrop` from `AppColors` if nothing uses it any more, and update
the mention of the package in `vendor/README.md` if it reads as current.
Verified by manual device testing, as the conventions say for widgets.
