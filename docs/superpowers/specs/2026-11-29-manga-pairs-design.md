# Manga reader: single pages in landscape, pairs on demand

## Why

On a small device a page fitted whole in portrait is too small to read, and
zooming in means panning around. In landscape the screen is as wide as a
panel row, so one page zoomed to the screen's width reads with a vertical
scroll only. The automatic landscape pairing (cover alone, then 1–2, 3–4, …)
gets in the way of that, and pairs pages wrongly on some volumes anyway:
mokuro records nothing about which pages face each other (a `.mokuro` page
has only `img_path`, `img_width`, `img_height` and its blocks).

## What it does

- **No automatic pairing.** Every page is shown alone, in portrait and in
  landscape.
- **Zoom.** The layout is always the spread fitted whole, so zoom 1 is
  "fitted whole" and stays the zoom-out limit (the viewport's
  `minimum-scale=1`). The default zoom on showing a spread:
  - portrait, single page: fitted whole (zoom 1), as today;
  - landscape, single page: the page's width, scrolled to the top;
  - a pair, either orientation: fitted whole (zoom 1).
  Scrolling down a zoomed page is the user's finger; page turns (tap
  zones, swipes, volume keys, the bar) go straight to the next spread, as
  today.
- **Pair button** in `MokuroReaderBar`, in both orientations. On page N it
  marks N as a pair: N and N+1 are shown together, N on the right. On a
  pair it unmarks it. Disabled on the last page.
- **Marks** live in memory for the open volume only, forgotten when it is
  closed. Spreads are derived from them: going to any page of a pair shows
  the pair; "next" from the pair N, N+1 goes to N+2, "previous" from N+2
  goes back to the pair. A new pair discards any pair it overlaps (marking N
  while N+1, N+2 is a pair unmarks N+1), so a page is in one pair at most.
- **The saved position** stays "the highest page shown", so a pair saves
  N+1.

## E-ink: one clean draw

In landscape single-page in the E-ink theme, the app covers the screen in
white on `turn` (on the Supernote too, where today it only arms the full
refresh). Under the cover the page draws the new spread fitted whole, the
app zooms to the page width and scrolls to the top, waits for the zoom
change to be reported, then arms the panel's full refresh (if it has one)
and removes the cover. The panel sees old page → white → new page, zoomed,
fully refreshed. Elsewhere the existing turn handling is unchanged; outside
the E-ink theme there is no cover, and the whole page may show for a frame
before zooming in.

## Approaches

- **A, chosen: lay out fitted whole, zoom in from the app.** The page keeps
  today's layout; the `page` event carries the page-width zoom factor, and
  the app zooms the WebView to it (replacing today's zoom reset on `page`,
  `reader_mokuro_source_page.dart`). Pairs and portrait need nothing new.
- **B: lay out at page width and let the WebView zoom out below 1.**
  Rejected: Chromium does not zoom out past the content's width, which is
  the screen's, so zooming out to "fitted whole" would need a faked wider
  layout.
- **Screenshot cover instead of white.** Covering with a WebView screenshot
  of the old page would spare the white step, at the cost of a screenshot
  before every turn. Kept for later if the white step bothers.

## Constraints

- The protocol changes (the `page` event's zoom factor, a command to toggle
  the pair), so `PROTOCOL_VERSION` in `reader.js` and
  `MokuroBridge.protocolVersion` are bumped together.
- The page stores nothing; marks are its memory or the app's, not a
  preference or a database row.

## Left to the builder

- Whether the marks live in the page or in the app (the page derives the
  spreads either way), and the command's shape.
- How the zoom is applied exactly (resetting then zooming, or one relative
  `zoomBy` from the reported scale) and how the scroll to the top is done,
  checked on the device.
- The pair button's icon and its label in `strings.i18n.json`.
- Whether a rotation re-applies the default zoom (proposed: yes, it
  re-lays the spread out).
