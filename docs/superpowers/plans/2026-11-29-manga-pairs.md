# Manga pairs and landscape width zoom Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Show every manga page alone, zoomed to the page width in
landscape, with pairs marked on demand from the bar, and a single clean
e-ink draw when the zoom changes.

**Architecture:** The page (`assets/manga-reader/reader.js`) keeps its
fitted-whole layout, derives its spreads from in-memory pair marks, and
tells the app the zoom each spread wants (`turn` and `page` carry it). The
app applies that zoom natively (`zoomBy`, `scrollTo`), behind the E-ink
white cover when the zoom changes.

**Tech Stack:** Plain JS page, Dart/Flutter, flutter_inappwebview 6
(Android 1.1.3).

**Spec:** `docs/superpowers/specs/2026-11-29-manga-pairs-design.md`

## Global Constraints

- `PROTOCOL_VERSION` (reader.js) and `MokuroBridge.protocolVersion` both
  go from 3 to 4.
- The page stores nothing; pair marks are a JS `Set` for the open volume.
- `flutter analyze` clean (infos included), `flutter test` passing; new
  public members carry `///` docs; British spelling; hand-format.
- Strings in `lib/i18n/strings.i18n.json`, then `dart run slang`.
- Facts used: plugin `getZoomScale()` is normalised (1 = fitted whole, the
  layout's `initial-scale=1`); `onZoomScaleChanged` reports raw
  (density-multiplied) scales; `zoomBy` is relative and clamped to the
  viewport's 1–5; `scrollTo` takes physical pixels.

## Review Focus

- A wide image (a printed spread) in landscape: its zoom is
  `max(1, viewportWidth / slotWidth)`, often 1, and must then take the
  non-zoom path.
- Rotation without a page change: the spread is redrawn at the new zoom,
  so `turn` and `page` must fire when the zoom changes, not only the pages.
- A user pinch-zoom followed by a turn to a fitted-whole spread: the reset
  goes through the same zoom path (cover in E-ink), not a bare `zoomBy`.
- A `turn` or `page` that never gets its zoom change reported: waiting is
  bounded (timeout), the cover always comes down.
- Pairing the page before an existing pair (N while N+1, N+2 is one):
  the old pair is dropped, N+2 shows alone.

---

### Task 1: Page — pairs, per-spread zoom, protocol 4

**Files:**
- Modify: `assets/manga-reader/reader.js`

**Interfaces:**
- Produces (events): `turn` → `{type, zoom}`; `page` →
  `{type, pages, count, zoom, left, top}`, `left`/`top` the shown slot
  row's top-left in CSS px at zoom 1.
- Produces (commands): `togglePair()`, `painted()` (resolves after two
  animation frames).

- [ ] **Step 1:** `pairPages(count, pairs)`: walk the pages; a page in
  `pairs` with a next page starts `[i, i+1]`, every other page is `[i]`.
  `let pairs = new Set()`. Replace both `isLandscape()` uses with it.
- [ ] **Step 2:** `buildSpread` also returns `zoom` (landscape and one page:
  `max(1, viewportWidth / slotWidth)`, else 1), `left`, `top` (the row's
  offset in the viewport, from the same sizes).
- [ ] **Step 3:** `render`/`showSlots` compare a key `pages.join() + '@' +
  zoom` instead of the pages; `turn` is sent with `zoom` whenever the key
  changes, the first render included; `page` (with `zoom`, `left`, `top`)
  likewise. `shownPages` stays the pages, for `nextPage`'s end check.
- [ ] **Step 4:** `togglePair()`: on a pair `[N, N+1]` delete N; on a
  single N with a next page, delete N+1 and add N. Then re-derive spreads,
  `current = spreadOf(N)`, `anchor = N`, render. `painted()`. Register both.
- [ ] **Step 5:** Swipes (`onTouchEnd`) compare `visualViewport.scale`
  with the shown zoom instead of 1 (see the question to the user).
- [ ] **Step 6:** `PROTOCOL_VERSION = 4`; header comment updated.
- [ ] **Step 7: Verify** in headless Chromium against a fixture volume
  with `?debug=1`: portrait and landscape logs (`page` zoom 1 / > 1),
  `togglePair` then `nextPage`/`prevPage` give `[N,N+1]` → `[N+2]` →
  `[N,N+1]`, overlap case.

### Task 2: Bridge — turn and page zoom

**Files:**
- Modify: `lib/src/media/sources/mokuro_bridge.dart`
- Test: `test/media/mokuro_bridge_test.dart`

**Interfaces:**
- Produces: `MokuroTurnEvent.fromJson` with `double zoom`;
  `MokuroPageEvent` gains `double zoom`, `double left`, `double top`, and
  `({int x, int y}) scrollOffset(double devicePixelRatio)` =
  `(left * zoom * dpr).round(), (top * zoom * dpr).round()`;
  `onTurn: Future<void> Function(MokuroTurnEvent)?`;
  `Future<void> togglePair()`, `Future<void> painted()`.

- [ ] **Step 1: Failing tests:** protocol version is 4; a turn
  `{'zoom': 2.5}` reads `zoom == 2.5` (ints accepted, `{'zoom': 1}` →
  1.0); a page `{'pages': [4], 'count': 10, 'zoom': 2, 'left': 100.5,
  'top': 0}` reads them and `scrollOffset(2)` is `(x: 402, y: 0)`.
- [ ] **Step 2:** Run `flutter test test/media/mokuro_bridge_test.dart`,
  expect failures.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Tests pass.

### Task 3: App — apply the zoom, E-ink cover, pair button

**Files:**
- Modify: `lib/src/pages/implementations/reader_mokuro_source_page.dart`,
  `lib/src/pages/implementations/mokuro_reader_bar.dart`,
  `lib/i18n/strings.i18n.json` (+ `dart run slang`)

**Interfaces:**
- Consumes: Task 2's events and commands.

- [ ] **Step 1:** `_onTurn(MokuroTurnEvent)`: in E-ink, if
  `(event.zoom - await getZoomScale()).abs() > 0.01`, show the cover,
  remember to refresh on uncover if `EinkRefresh` is available, await the
  frame, return; else today's path.
- [ ] **Step 2:** `_onPage`: cancel the flash timer, then `_applyZoom`:
  if the scale differs, `zoomBy(target / current)` and wait for
  `onZoomScaleChanged` (timeout 500 ms); `scrollTo` the event's
  `scrollOffset(devicePixelRatio)` whenever `zoom > 1`; `painted()`. Then
  arm the refresh if remembered, hide the cover. Replaces the
  `zoomBy(0.02)` reset; `_zoomScale` goes.
- [ ] **Step 3:** Bar: `onTogglePair`; an `IconButton` with
  `isSelected: firstShown != lastShown`, `Icons.auto_stories_outlined` /
  `Icons.auto_stories`, tooltip `manga_pair` "Show with the next page" /
  `manga_unpair` "Show alone", disabled on a single last page. Placed
  before the page label.
- [ ] **Step 4:** `flutter analyze`, `flutter test` clean.
- [ ] **Step 5:** CLAUDE.md's manga paragraph: pairs, zoom, cover.
- [ ] **Step 6:** Commit; device check is the user's.
