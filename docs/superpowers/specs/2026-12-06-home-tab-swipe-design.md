# Swiping between home tabs

## Intent

On the home page, swiping left or right moves to the next or previous tab
(Novels, Manga, Dictionary), as in a typical Android app. The bottom bar keeps
working as it does now.

## Goals

- The tab follows the finger while dragging; releasing past half the width,
  or flicking, settles on the neighbour, otherwise it springs back.
- The bottom bar follows the swipe, and tapping it slides to the chosen tab.
- Every tab keeps its state across switches, as with today's `IndexedStack`:
  library scroll positions, the Dictionary tab's history scroll and search bar.

## Non-goals

- No wrap-around: swiping past the first or last tab does nothing (the usual
  overscroll edge).
- No e-ink tuning (the slide stays animated; e-ink is a later pass).
- No setting to turn swiping off.

## Approaches

1. **`PageView` (chosen).** Replaces the `IndexedStack` in `HomePage`; the
   page follows the finger. Off-screen tabs are kept alive with a keep-alive
   wrapper.
2. **Fling detector on the `IndexedStack`.** Switches instantly on a
   horizontal flick, with no movement during the drag: simpler, but not the
   feel asked for.

`TabBarView` was dropped: it is a `PageView` tied to Material's top tab
controller, which the bottom bar does not use.

## Design

- `HomePage` owns a `PageController` whose initial page is
  `Preferences.currentHomeTabIndex`; `buildBody` returns a `PageView` over
  `tabBodies`, each wrapped so it is kept alive.
- `onPageChanged` is the one place a tab change takes effect: it writes
  `currentHomeTabIndex`, rebuilds (so the bar follows), and runs the existing
  Dictionary refresh (`shouldRefreshTabs` / `refreshTab`). Because it fires as
  soon as the page crosses halfway, the bar updates mid-swipe, as on Android.
- Tapping a different tab in the bar animates the controller to it; the
  preference is then written by `onPageChanged`. Tapping the current tab keeps
  today's behaviour (close the Dictionary search, scroll to top).
- The Dictionary search left open is treated as tapping the bar treats it
  today: it stays open on that tab, and is still open on return. (My call:
  consistent with the bar, and no special case.)

## Left to the builder

- The keep-alive wrapper's form (a small private
  `AutomaticKeepAliveClientMixin` widget is the usual one).
- The animation's duration and curve for bar taps.
- Whether jumping across two tabs (Novels to Dictionary) slides past Manga or
  jumps straight there; sliding past is the default `animateToPage` behaviour
  and acceptable.

Verified by manual device testing (the change is in a page; there is no unit
test for it), plus `flutter analyze`.
