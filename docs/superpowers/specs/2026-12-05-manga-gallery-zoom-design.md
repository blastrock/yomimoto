# Manga reader: gallery-style zoom and page turns

## Intent

The manga reader should feel like a phone's gallery app. Today four things
break that:

1. Zoomed in, there are blank borders around the page: the page is
   off-centre, or even off-screen, worst in landscape.
2. Zoomed in, turning a page means panning to the far edge, into the blank.
3. Double-tap, and double-tap-and-drag, do not zoom as in an image viewer.
4. Turning away from a page and back loses its zoom and position.

All four come from one cause. The zoom is Android WebView's own pinch zoom
of the whole document, which is the size of the screen with the spread
centred in it. Zooming scales the blank margins with the page, and they can
be panned into. Swipes stop turning past the row's width. Double-tap is
switched off (`touch-action: manipulation`) so that word taps are not
delayed, and WebView has no double-tap-and-drag. The app resets the zoom
on every page (`_applyZoom`: `zoomBy`, `scrollTo`).

## Goals

- The page never shows blank space beyond its edges when it is bigger than
  the screen in that direction, and stays centred in a direction where it
  is smaller.
- Pinch zoom, one-finger pan with momentum, double-tap zoom, and
  double-tap-and-drag zoom, behaving as in a gallery.
- Zoomed in, a swipe at the page's edge turns the page.
- Each spread keeps its zoom and position while the volume is open.
- Word taps stay instant.

## Non-goals

- No sliding animation on page turns: the next page does not follow the
  finger. (Decided; may come later. The per-spread table below must not
  stand in its way, but nothing is built for it now.)
- No e-ink tuning of the new gestures (redraws during pinch, pan or
  momentum). That is the later e-ink pass.
- No change to what a tap on text does, to pairing, to tap zones, volume
  keys or the bar, beyond what is stated here.
- Nothing persisted: the table lives in the page's memory only.

## Anti-goals

- A word tap that waits for a possible double-tap.
- A pan or pinch that ends in a lookup, a page turn or the bar.
- Losing long-press text selection in bubbles, or the e-ink panel refresh
  on page turns.

## Approaches

1. **The reader page handles gestures itself (chosen).** WebView zoom is
   switched off; `reader.js` reads touches and moves and scales the spread
   with a CSS transform. The app no longer zooms.
2. **Flutter handles gestures and transforms the WebView.** Rejected:
   scaling a native view scales an already drawn picture (blurry), and every
   tap and selection would need translating back to page coordinates.
3. **Keep WebView zoom and patch around it.** Rejected: WebView offers no
   way to bound panning to the page, centre a smaller page, or do
   double-tap-and-drag: three of the four problems.

Within 1, the gesture code is hand-written, about 300 lines (user's
choice). Libraries looked at: anvaka/panzoom (its bounds let blank space
show, its double-tap is everywhere), timmywil's @panzoom/panzoom (no
momentum, no double-tap), PhotoSwipe (a full lightbox the reader would have
to bend around), @use-gesture (recognition only). None handles the rules
that matter here (text taps and tap zones never zoom, edge-swipe turns,
double-tap-and-drag, the per-spread table); each would own the touch events
alongside the reader's own classification; and the page has no build step,
so it would be vendored by hand. They would save only the zoom arithmetic.

The user asked about smoothness: JS zoom runs a handler on the main thread
per finger move, where WebView's zoom runs on the compositor alone. Each
update only sets a transform, at most once per frame, on a small page, so
it should be smooth; the user chose to build it and judge on the device.

## Behaviour

Zoom is measured relative to the spread fitted whole: 1 is fitted whole.

### Fit and limits

- A spread opens fitted whole, except a single page in landscape, which
  opens at the page's width, its top at the top of the screen (kept from
  today, by the user's choice). That is the spread's **default** zoom.
- Fitted whole (1) is the zoom-out limit, in every orientation.
- The zoom-in limit is 5, in every orientation (user's choice: kept simple;
  a landscape single page already opens at about 2.5, and the limit will be
  revisited if that leaves too little room).
- In a direction where the scaled spread is smaller than the screen, it is
  centred and cannot be panned. In a direction where it is larger, panning
  stops at its edges: no blank space shows.

### Gestures

- **Pinch** zooms around the fingers' midpoint and pans with it.
- **One finger** pans. On release, the pan carries on with momentum and
  decelerates, stopping at the edges. Any new touch stops it.
- **Taps.** A tap is a touch that neither moved past a small slop nor
  became a pinch; a pan or pinch is never a tap.
  - A tap on text looks it up at once, as today, and never starts a
    double-tap (user's choice).
  - A tap in the outer quarters of the screen (the tap zones), off text,
    turns the page at once, as today, and never starts a double-tap (user's
    choice): rapid taps there turn several pages.
  - A tap in the middle half, off text, waits about 250 ms for a second
    tap. If none comes, it does what a tap there does today: dismisses a
    shown bubble, or else opens the bar.
  - A tap in a tap zone while a bubble is shown dismisses it, as today,
    without turning.
- Double-tap and double-tap-and-drag therefore only start in the middle
  half: near the left and right edges, one pinches instead.
- **Double-tap** (both taps off text): at the default zoom, zooms to 2.5×
  the default, at most the limit, keeping the tapped point under the
  finger; at any other zoom, returns to the default zoom and position. The
  change animates briefly (about 200 ms), as in a gallery.
- **Double-tap-and-drag**: the second touch stays down and moves past the
  slop: the zoom follows the finger continuously around the double-tap
  point, dragging down zooming in and up zooming out, as in Google Photos
  and Maps. Lifting ends it. It too only starts off text.
- **Long-press** on bubble text still selects it natively, with the
  existing context menu. A touch on a native selection handle drags the
  handle, not the page.

### Turning pages

- Pages are right to left: a swipe towards the right turns to the next
  page, towards the left to the previous one (as today).
- A horizontal swipe (one finger, no pinch, |dx| > 50 px and
  |dx| > 2|dy|, as today) turns the page if, when the finger went down,
  the spread was already at the edge it is being swiped away from: for a
  swipe towards the right, the spread's left edge was on screen. At fit
  zoom both edges are on screen, so swipes always turn, as now. Zoomed in,
  the user pans to the edge, lifts, and swipes again.
- The turn happens on release: the new spread replaces the old one at
  once, with no slide.
- Tap zones, volume keys, the bar's buttons, go-to-page and pairing behave
  as today.

### Per-spread memory

- A table, keyed by the spread's pages, holds each spread's zoom and
  position. It is the only record: showing a spread draws it from its
  entry (or the default when it has none), and every gesture updates the
  entry. The on-screen state is never the source of truth (so that a
  later sliding turn could draw three spreads from it).
- Entries live until the volume is closed (the page is discarded).
- An orientation change empties the table: every spread goes back to its
  default fit for the new orientation. Other resizes (system bars) keep
  the entries and re-clamp them to the new bounds (my call).
- Pairing or unpairing creates spreads with new keys, which start at the
  default. Going back to an earlier arrangement finds that arrangement's
  old entries, if any (my call: a natural consequence of keying by pages).
- Opening a volume, or peeking into one, starts with an empty table.

## The how, as decided

### Page side (`assets/manga-reader/`)

- WebView zoom off: `index.html`'s viewport gets `user-scalable=no` (and
  `maximum-scale=1`); `reader.css` sets `touch-action: none` where it
  sets `manipulation` now. If the WebView still zooms, the app's WebView
  settings also turn zoom off (`supportZoom: false`).
- The spread is laid out as now, fitted whole and centred, and a single
  CSS transform (`translate` then `scale`) on one element applies the
  spread's zoom and position. Layout is never redone during a gesture.
  `will-change: transform` is set during a gesture and removed after, so
  the spread re-renders sharp at rest.
- Updates are batched to one per animation frame.
- The `click` handler and the touch swipe handler are replaced by one
  gesture handler (pointer or touch events: the builder's call) that
  decides between tap, double-tap, double-tap-and-drag, pan, pinch and
  swipe. A tap on text still uses `caretRangeFromPoint`, which works
  through transforms. `screenPoint` loses its visual viewport arithmetic,
  as the visual viewport no longer zooms.
- `shownWidthZoom` and the zoom in `spreadKey` go: a re-render of the same
  pages is not a turn.

### Protocol (version 5)

- `turn` is sent before a different set of pages is drawn, and only then;
  it loses `zoom`.
- `page` loses `zoom`, `left` and `top`.
- `PROTOCOL_VERSION` in `reader.js` and `MokuroBridge.protocolVersion`
  become 5.

### App side

- `ReaderMokuroSourcePage` no longer zooms or scrolls the WebView:
  `_applyZoom`, `_zoomChanged`, `_zoomTolerance`, `_zoomTimeout` and
  `onZoomScaleChanged` go.
- E-ink: `_onTurn` keeps arming the panel's full refresh where it exists,
  and the white cover elsewhere, which `page` removes. The "zoom changes,
  so cover even on the Supernote and refresh on uncover" path
  (`_refreshOnUncover`) goes, since a spread is now drawn at its own zoom
  in one frame.
- `MokuroTurnEvent` and `MokuroPageEvent` lose their zoom fields and
  `scrollOffset`; `test/media/mokuro_bridge_test.dart` follows.
- The `painted` command goes if nothing uses it any more (`page` is
  already sent once the spread is painted).
- CLAUDE.md's manga paragraphs are updated: the zoom is the page's own,
  the app applies none, and the white cover is no longer used for zoom
  changes.

## Verification

There are no JS tests in the app. Behaviour is checked by hand:

- First, before building on it: on the emulator, with WebView zoom off and
  `touch-action: none`, long-press selection in a bubble still works, and
  a pinch does not start one.
- In a desktop browser with `?debug=1` and touch emulation, for quick
  iteration.
- On the emulator (`emulator-5554`), portrait and landscape: each
  behaviour above, including pair/unpair, go-to-page, rotation, peek, and
  a lookup tap at several zooms (popup placement, card image).
- On the user's devices, for smoothness: their judgment.

## Left to the builder

- Pointer events or touch events; exact slop, momentum decay, double-tap
  timing (about 250 ms), the drag-zoom factor, animation easing.
- How an entry stores position (translation, or a page point at the screen
  centre), as long as it re-clamps correctly.
- How the code is split inside `reader.js`.
