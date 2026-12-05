# Manga gallery-style zoom Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The manga reader zooms, pans and turns pages like a gallery app, with each spread's zoom and position remembered while the volume is open.

**Architecture:** WebView zoom is switched off. The reader page (`assets/manga-reader/`) owns every gesture: a DOM-free recogniser (`gestures.js`) turns pointer events into intents, pure geometry (`view.js`) computes bounded views, and `reader.js` keeps a per-spread table of views and applies the current one as one CSS transform on `#spread`. The app stops zooming the WebView; the protocol drops its zoom fields (version 5).

**Tech Stack:** Hand-written ES modules (no build step), `node:test` for the two pure modules, Flutter/Dart (`flutter_inappwebview`) on the app side.

**Spec:** `docs/superpowers/specs/2026-12-05-manga-gallery-zoom-design.md`

## Global Constraints

- No new dependency, JS or Dart. `node:test` is built into Node.
- Zoom 1 = the spread fitted whole. Zoom limits: 1 to 5, in every orientation.
- Default view: fitted whole; a single page in landscape at the page's width, capped at 5, top of the page at the top of the screen.
- Double-tap at the default zoom: to `min(5, 2.5 × default zoom)` around the tapped point; elsewhere: back to the default view; animated, about 200 ms.
- Double-tap timing about 250 ms; long press (no tap) from 500 ms.
- Tap zones: the outer quarters (`x < 0.25 W` next page, `x > 0.75 W` previous page). Taps there and taps on text act at once and never start a double-tap. Only the middle half waits.
- Swipe turn: one finger, no pinch, `|dx| > 50` and `|dx| > 2|dy|` (CSS px), and the spread was at that edge when the finger went down. Towards the right = next page.
- Turns happen on release with no slide.
- Per-spread table keyed by the spread's pages (`pages.join()`); emptied on orientation change; re-clamped on other resizes; never persisted.
- `PROTOCOL_VERSION` (reader.js) and `MokuroBridge.protocolVersion` are 5.
- Conventions (CLAUDE.md): British spelling; `///` docs on every public Dart member; format new Dart by hand to match the file; `flutter analyze` clean, infos included; `MokuroBridge`/`Jidoujisho*` names unchanged.
- Commit each task with `jj describe -m "..."` then `jj new`, ending messages with the session's attribution lines. Never move bookmarks.

## Review Focus

1. **A pan, pinch or drag-zoom that ends over text or a tap zone** must not look up, turn or open the bar. Pinned by the recogniser tests in Task 3 (`pan never taps`, `pinch then lift one finger is nothing`).
2. **Rotating mid-volume, then rotating back**: every spread shows at its default for the new orientation, never off-screen. Pinned by `clampView` tests (Task 2) and the rotation check in Task 4.
3. **A second tap that lands in a tap zone shortly after a middle tap** must turn the page, not double-tap. Pinned by `second tap in a zone is a zone tap` (Task 3).
4. **Long-press selection in a bubble** keeps working with WebView zoom off, and its release is not a tap. Gate in Task 1, test `long press is not a tap` (Task 3).
5. **Turning while momentum or the double-tap animation runs**: the animation stops and the new spread is drawn from its own entry, not moved by the old animation. Pinned by the manual check in Task 4.

---

## File Structure

- `assets/manga-reader/view.js` (new): pure geometry. Views, bounds, defaults, zoom around a point, edges, double-tap target. No DOM.
- `assets/manga-reader/gestures.js` (new): pure gesture recogniser. Pointer events in, intents out, timers injected. No DOM.
- `assets/manga-reader/reader.js`: wiring. DOM events → recogniser, intents → per-spread table → transform; momentum and animation; turns, taps, menu as before.
- `assets/manga-reader/reader.css`, `index.html`: WebView zoom off, `touch-action: none`.
- `test/manga_reader/view.test.mjs`, `test/manga_reader/gestures.test.mjs` (new): `node:test`.
- `.github/workflows/main.yml`: a step running them.
- `lib/src/media/sources/mokuro_bridge.dart`, `lib/src/pages/implementations/reader_mokuro_source_page.dart`, `test/media/mokuro_bridge_test.dart`: protocol 5, app stops zooming.
- `CLAUDE.md`: manga paragraphs and the commands list.

Coordinates throughout are CSS px of the WebView. `#spread` stays viewport-sized and lays the row out fitted whole and centred, as now; the view's transform is `translate(x px, y px) scale(zoom)` with `transform-origin: 0 0`. A point `p` of the layout is on screen at `p * zoom + (x, y)`.

---

### Task 1: Protocol 5, WebView zoom off, the app stops zooming

**Files:**
- Modify: `assets/manga-reader/index.html` (viewport)
- Maybe modify: `lib/src/media/sources/reader_mokuro_source.dart` (`webViewSettings`, see Step 1)
- Modify: `assets/manga-reader/reader.css` (`touch-action`)
- Modify: `assets/manga-reader/reader.js` (`PROTOCOL_VERSION`, `turn`/`page` messages, `spreadKey`, `buildSpread`, `painted`)
- Modify: `lib/src/media/sources/mokuro_bridge.dart`
- Modify: `lib/src/pages/implementations/reader_mokuro_source_page.dart`
- Modify: `test/media/mokuro_bridge_test.dart`
- Modify: `CLAUDE.md` (manga paragraphs: zoom and the white cover)

**Interfaces:**
- Produces: messages `{ type: 'turn' }` (before different pages are drawn, only then) and `{ type: 'page', pages, count }`. `MokuroBridge.onTurn: Future<void> Function()?`; `MokuroTurnEvent` deleted; `MokuroPageEvent` keeps `pages`, `count`, `first`, `last` only. `MokuroBridge.painted` and the page's `painted` command deleted.
- `buildSpread()` keeps returning the row's box at zoom 1 (as `box: { left, top, width, height }`) and `fitWidth: pages.length === 1 && isLandscape()`, for Task 4; it no longer returns `zoom`/`widthZoom`. `spreadKey(spread) = spread.pages.join()`.

- [ ] **Step 1: Gate: long-press selection with WebView zoom off.** Set the viewport to `width=device-width, initial-scale=1, minimum-scale=1, maximum-scale=1, user-scalable=no` and `touch-action: none` in place of `manipulation` (keep the comment accurate: the page handles every gesture itself). Build and install a debug APK on `emulator-5554` (`ANDROID_HOME=/home/blastrock/android/android-sdk-linux`), import a test volume, and long-press a word in a bubble. Expected: the text is selected and the app's context menu shows; pinch does not zoom the WebView (if it still does, also set `supportZoom: false` in `ReaderMokuroSource.webViewSettings`). **If selection no longer works, stop and report to the user before going further.**

- [ ] **Step 2: Update the Dart tests** in `test/media/mokuro_bridge_test.dart`: `protocolVersion` is 5 (and 5 compatible, 4 not); `MokuroPageEvent` reads `pages` and `count` from `{ 'pages': [5, 6], 'count': 200 }`; the `MokuroTurnEvent` group and the `scrollOffset` test are deleted.

- [ ] **Step 3: Run them to see them fail**

Run: `flutter test test/media/mokuro_bridge_test.dart`
Expected: FAIL (protocol 4).

- [ ] **Step 4: Bridge.** In `mokuro_bridge.dart`: `protocolVersion = 5`; remove `MokuroTurnEvent`, the page event's `zoom`/`left`/`top`/`scrollOffset`, and `painted()`; `onTurn` becomes `Future<void> Function()?` documented as "Called before the page draws different pages. The page waits until the returned future completes."; `_dispatch` calls `onTurn?.call()`.

- [ ] **Step 5: Page.** In `reader_mokuro_source_page.dart` remove `_applyZoom`, `_zoomChanged`, `_zoomTolerance`, `_zoomTimeout`, `onZoomScaleChanged`, `_refreshOnUncover`. `_onTurn()`: E-ink theme only; the panel's full refresh where `EinkRefresh.instance.isAvailable`, falling back to the cover on `PlatformException`; otherwise the cover for `_flashDuration` and the `_flashTimeout` timer, as now. `_onPage` hides the cover directly after updating the item. `_hideFlash` only cancels the timer and hides the cover. Update the doc comments of `_onTurn`/`_hideFlash` to match.

- [ ] **Step 6: Reader page.** In `reader.js`: `PROTOCOL_VERSION = 5`; `turn` and `page` messages as in Interfaces; `spreadKey` from pages only; remove `shownWidthZoom`, the `zoom` computation, and `painted` from `window.mokuroHost`. Swipes keep turning (the old `shownWidthZoom` guard goes; Task 4 replaces it with the edge rule).

- [ ] **Step 7: Run the checks**

Run: `flutter test && flutter analyze`
Expected: all tests pass; `No issues found!`.

- [ ] **Step 8: Device check.** On the emulator: open a volume, turn by swipe, tap zone and volume key, in portrait and landscape; look up a word. In the E-ink theme: turns still put up the cover (the emulator has no Supernote refresh) and it comes down. Expected: all work; no zoom anywhere (landscape now opens fitted whole until Task 4).

- [ ] **Step 9: CLAUDE.md.** In the manga paragraphs: the layout's zoom is the page's own, the app applies none; drop "which the app applies natively (`zoomBy`, `scrollTo`…)" and the paragraph's "When the zoom changes, the white cover is used on the Supernote too…"; `turn` is sent before different pages, without zoom. Task 4 fills in the gestures.

- [ ] **Step 10: Commit**: `Turn WebView zoom off in the manga reader; protocol 5`.

---

### Task 2: View geometry (`view.js`) and its node tests in CI

**Files:**
- Create: `assets/manga-reader/view.js`
- Create: `test/manga_reader/view.test.mjs`
- Modify: `.github/workflows/main.yml` (a step after "Test")
- Modify: `CLAUDE.md` (Commands block: the node test line)

**Interfaces:**
- Produces (all exported from `view.js`, all pure):
  - type `Box = { left, top, width, height }`: the row at zoom 1, in layout px.
  - type `Viewport = { width, height }`.
  - type `View = { zoom, x, y }`.
  - `MIN_ZOOM = 1`, `MAX_ZOOM = 5`.
  - `clampView(view: View, box: Box, viewport: Viewport): View`: zoom clamped to [1, 5]. Per axis, if the scaled row fits, it is centred; else translation clamped so no blank space shows.
  - `defaultView(box: Box, viewport: Viewport, fitWidth: boolean): View`: `fitWidth` false → zoom 1, centred. True → `zoom = min(5, viewport.width / box.width)`, row's left at screen 0, row's top at screen 0, then clamped.
  - `zoomAround(view: View, zoom: number, px: number, py: number, box, viewport): View`: the layout point under screen `(px, py)` stays there; result clamped.
  - `panBy(view, dx, dy, box, viewport): View`: translation moved, clamped.
  - `edgesOnScreen(view, box, viewport): { left: boolean, right: boolean }`: whether the row's left/right edge is on screen (0.5 px tolerance).
  - `isDefaultZoom(view, def: View): boolean`: zooms within 0.01.
  - `doubleTapView(view, def, px, py, box, viewport): View`: `isDefaultZoom` → `zoomAround(view, min(5, 2.5 * def.zoom), px, py, …)`; else `def`.

- [ ] **Step 1: Write the failing tests** in `test/manga_reader/view.test.mjs` (`import { test } from 'node:test'`, `assert from 'node:assert/strict'`, `from '../../assets/manga-reader/view.js'`). Fixture: viewport `{ width: 1000, height: 600 }`; portrait page in landscape, `box = { left: 290, top: 0, width: 420, height: 600 }`.
  - `clampView centres an axis that fits`: `clampView({ zoom: 1, x: 37, y: -20 }, box, vp)` → `{ zoom: 1, x: 0, y: 0 }`.
  - `clampView keeps blank space off screen`: at zoom 4 (row 1680 × 2400), `x: 0` → `x = -290 * 4 = -1160`; `x: -5000` → `x = 1000 - 710 * 4 = -1840`; `y: 100` → `0`; `y: -9000` → `600 - 2400 = -1800`.
  - `clampView limits zoom`: zoom 0.5 → 1; zoom 9 → 5.
  - `defaultView fits whole`: `defaultView(box, vp, false)` → `{ zoom: 1, x: 0, y: 0 }`.
  - `defaultView fits width at the top`: `defaultView(box, vp, true)` → zoom `1000 / 420`, `x = -290 * zoom`, `y = 0`.
  - `defaultView caps the width zoom`: a box 100 wide → zoom 5.
  - `zoomAround keeps the point under the finger`: from `{ zoom: 1, x: 0, y: 0 }`, zoom 2 around (500, 300): the layout point (500, 300) maps to screen (500, 300) (before clamping changes nothing here); check `x = -500`, `y = -300`.
  - `zoomAround clamps`: zoom 4 around (0, 0) on this box yields the left-edge clamp `x = -1160`, `y = 0`.
  - `edgesOnScreen`: zoom 1 → both true. Zoom 4, `x = -1160` → left true, right false. Zoom 4, `x = -1840` → left false, right true. Zoom 4, in between → both false.
  - `doubleTapView zooms in from the default`: def `{ zoom: 1, x: 0, y: 0 }`, tap (500, 300) → zoom 2.5.
  - `doubleTapView caps at 5`: def zoom 2.38 (width fit) → zoom 5.
  - `doubleTapView goes back from any other zoom`: view zoom 3 → equals def.
  - `panBy stops at the edges`: zoom 4, `x = -1160`, `panBy(+300, 0)` → `x = -1160`.

- [ ] **Step 2: Run them to see them fail**

Run: `node --test test/manga_reader/*.test.mjs`
Expected: FAIL, cannot find module `view.js`.

- [ ] **Step 3: Implement `view.js`** with the signatures above. A file header comment in the style of `reader.js` (what the module is, the coordinate convention).

- [ ] **Step 4: Run them to see them pass**

Run: `node --test test/manga_reader/*.test.mjs`
Expected: `ℹ fail 0`.

- [ ] **Step 5: CI and docs.** Add to `.github/workflows/main.yml`, after "Test":

```yaml
      # The manga reader page's pure modules (view.js, gestures.js).
      - name: Test manga reader page
        run: node --test test/manga_reader/*.test.mjs
```

Add the same command to CLAUDE.md's Commands block, after `flutter test`, commented `# the manga reader page's pure modules`.

- [ ] **Step 6: Commit**: `Add the manga reader's view geometry`.

---

### Task 3: Gesture recogniser (`gestures.js`)

**Files:**
- Create: `assets/manga-reader/gestures.js`
- Create: `test/manga_reader/gestures.test.mjs`

**Interfaces:**
- Produces: `createGestureRecognizer(options): { down(e), move(e), up(e), cancel(e) }` where `e = { id: number, x: number, y: number, t: number }` (CSS px, ms).
  - `options.zoneOf(x): 'next' | 'prev' | 'middle'`
  - `options.isText(x, y): boolean`
  - `options.schedule(fn, ms): () => void` (returns a cancel function; tests pass a fake)
  - Callbacks, each optional: `onDown()` (first finger down: stop animations, snapshot edges); `onTap({ x, y })`; `onDoubleTap({ x, y })`; `onPan({ dx, dy })` (since the last call); `onPanEnd({ dx, dy, vx, vy })` (totals since down, velocity px/ms over the last ~100 ms); `onPinch({ scale, cx, cy, dcx, dcy })` (scale since the last call, current midpoint, midpoint motion since the last call); `onPinchEnd()`; `onDragZoom({ factor, x, y })` (factor since the last call, focal point = the double-tap point); `onDragZoomEnd()`.
- Constants exported: `SLOP = 10`, `DOUBLE_TAP_MS = 250`, `LONG_PRESS_MS = 500`, `DOUBLE_TAP_DISTANCE = 40`.

Rules the recogniser implements:
- A touch that moves past `SLOP` is a pan, never a tap. A touch held `LONG_PRESS_MS` or more is no tap.
- A second finger at any point turns the gesture into a pinch. Once pinching, nothing else fires until every finger is up.
- On release of a tap: `isText` → `onTap` at once. Else `zoneOf` not `'middle'` → `onTap` at once. Else schedule `onTap` after `DOUBLE_TAP_MS`, remembering the tap.
- A new down while a middle tap is pending, within `DOUBLE_TAP_MS` of its release, within `DOUBLE_TAP_DISTANCE`, in the middle zone and not on text: cancels the pending tap. Its release before `SLOP` → `onDoubleTap` at the first tap's point; its move past `SLOP` → drag-zoom, `factor = exp(dyStep / 200)` (down zooms in), until release → `onDragZoomEnd`. Any other new down: the pending tap fires at once first, then the new touch is handled normally.
- `cancel` ends whatever gesture is running without firing a tap.

- [ ] **Step 1: Write the failing tests** in `test/manga_reader/gestures.test.mjs`, with a fake scheduler (a list of `{ fn, at }` and a helper `advance(ms)`), `zoneOf` from a 1000 px width, `isText` true inside a rectangle (600–700, 100–200), and a recorder of callback calls. Tests:
  - `tap on text fires at once`
  - `tap in a zone fires at once` (x = 100; and two quick taps there → two `onTap`, no `onDoubleTap`)
  - `tap in the middle waits` (no `onTap` until `advance(250)`, then one)
  - `double tap in the middle` (→ one `onDoubleTap` at the first point, no `onTap`)
  - `second tap in a zone is a zone tap` (middle tap, then x = 100 within 100 ms → `onTap` middle, then `onTap` zone; no `onDoubleTap`)
  - `second tap on text is a text tap` (same, the second on text)
  - `pan never taps` (down, move 30 px, up over text → `onPan`/`onPanEnd`, no `onTap`)
  - `pan end reports totals and velocity`
  - `long press is not a tap` (down, up after 600 ms, no move → nothing)
  - `pinch reports scale and midpoint` (two fingers moving apart from 100 to 200 px → scale product 2)
  - `pinch then lift one finger is nothing` (no `onPan`, `onTap`, `onPanEnd` after; `onPinchEnd` once all are up)
  - `double tap and drag zooms` (second down, move down 200 px → product of factors `e`, then `onDragZoomEnd`; no `onDoubleTap`)
  - `cancel fires nothing`

- [ ] **Step 2: Run them to see them fail**

Run: `node --test test/manga_reader/*.test.mjs`
Expected: FAIL, cannot find module `gestures.js`.

- [ ] **Step 3: Implement `gestures.js`**: a small state machine (`idle`, `down`, `pan`, `pinch`, `secondDown`, `dragZoom`) over the active pointers by id.

- [ ] **Step 4: Run them to see them pass**

Run: `node --test test/manga_reader/*.test.mjs`
Expected: `ℹ fail 0`.

- [ ] **Step 5: Commit**: `Add the manga reader's gesture recogniser`.

---

### Task 4: Gestures, per-spread views and turns in `reader.js`

**Files:**
- Modify: `assets/manga-reader/reader.js`
- Modify: `assets/manga-reader/reader.css` (`#spread` transform origin)
- Modify: `CLAUDE.md` (manga paragraphs: gestures, the table)

**Interfaces:**
- Consumes: everything `view.js` exports (Task 2); `createGestureRecognizer` and its callbacks (Task 3); `buildSpread()`'s `box` and `fitWidth`, `spreadKey` (Task 1).
- Produces (module-level in `reader.js`): `views: Map<string, View>`, the per-spread table; `shown = { key, box, fitWidth }` for the spread on screen; `currentView()` = `views.get(shown.key) ?? defaultView(...)`; `setView(view)` = clamp, store in `views`, apply as `#spread`'s transform in the next animation frame.

- [ ] **Step 1: Transform.** `reader.css`: `#spread { transform-origin: 0 0; }`; a class `.moving { will-change: transform; }` added to `#spread` while a gesture, momentum or animation runs and removed when it ends. `showSlots` applies `currentView()` before the spread is painted (so `page` still follows the painted, zoomed spread in one frame).

- [ ] **Step 2: Wiring.** Replace the `click`, `touchstart` and `touchend` listeners with `pointerdown`/`pointermove`/`pointerup`/`pointercancel` feeding one recogniser (`pointerType` of `touch`; mouse pointers too, so `?debug=1` works with Chrome's touch emulation). `zoneOf` from `clientWidth` quarters. `isText(x, y)` = the existing text hit logic of `onClick` (block via `document.elementFromPoint`, caret via `caretFromPoint`, offset inside the text), factored into `textAt(x, y): { block, offset } | undefined` and reused by the tap handler. `screenPoint` returns client coordinates unchanged (no visual viewport arithmetic). Keep `selectionchange`.

- [ ] **Step 3: Intents.**
  - `onDown`: stop momentum and animation; snapshot `edgesOnScreen(currentView(), …)`.
  - `onTap`: today's `onClick` logic from a point: text → show block, send `tap`; else a shown block → dismiss (no turn, also in a zone); else zone → `nextPage`/`prevPage`, middle → `menu`.
  - `onPan`: `setView(panBy(...))`. `onPanEnd`: if the swipe rule holds against the snapshot (towards the right needs `left`, towards the left needs `right`) → turn; else momentum from `(vx, vy)`, decaying per frame, stopping when slow or when clamping stops it.
  - `onPinch`: `zoomAround` by `scale` at the midpoint, then `panBy(dcx, dcy)`.
  - `onDoubleTap`: animate over ~200 ms to `doubleTapView(...)` (interpolate zoom and translation; clamp each frame).
  - `onDragZoom`: `zoomAround(view, view.zoom * factor, x, y, …)`.
  - A turn (any path: swipe, zone, keys, bar, go-to-page, pairing) stops momentum and animation before the new spread is drawn from its own entry.

- [ ] **Step 4: Resize.** In the `resize` handler: if `isLandscape()` changed since the last layout, `views.clear()`. Then relayout as now; the shown spread's entry is re-clamped against its new box by `setView`.

- [ ] **Step 5: Run the pure tests and lint-free check**

Run: `node --test test/manga_reader/*.test.mjs && flutter analyze`
Expected: `ℹ fail 0`; `No issues found!`.

- [ ] **Step 6: Browser check.** Serve a directory holding `manga/` (the assets) and `volume/` with `python3 -m http.server`, open `manga/index.html?debug=1` in Chrome with touch emulation, and check pan bounds, centring, double-tap, momentum and the `turn`/`page`/`tap`/`menu` logs.

- [ ] **Step 7: Device check** on `emulator-5554` (pinch with Ctrl-drag in the emulator), portrait and landscape:
  - Pinch in on a portrait page in landscape: no blank space reachable; zoomed out, the page is centred.
  - Landscape single page opens at width, top first; vertical pan, horizontal swipe turns.
  - Zoomed in: a swipe pans; at the edge a new swipe turns.
  - Middle double-tap zooms 2.5× around the point; again returns. Double-tap-and-drag zooms. A double-tap near the edges turns twice.
  - Text taps are instant at several zooms; the popup is on the right side; a card's image is the page.
  - Turn away and back (swipe, keys, go-to-page): zoom and position are restored. Rotate: defaults. Pair/unpair: the new spread at its default.
  - Start a fling, then press a volume key at once: the new spread shows at its own view.
  - Long-press selection still works, its release does nothing else, and dragging a selection handle moves the handle, not the page.
  - E-ink theme: turns still cover/refresh; pinch has no cover.

- [ ] **Step 8: CLAUDE.md.** Rewrite the layout sentences of the manga paragraphs: the page owns zoom and pan (`view.js` geometry, `gestures.js` recogniser, both tested with `node:test`); zoom 1 is the spread fitted whole, the limit 5; the default view (single landscape page at its width); the per-spread table and when it empties; taps on text and in the tap zones are immediate, the middle half waits for a double-tap; the swipe-at-edge turn.

- [ ] **Step 9: Commit**: `Zoom, pan and turn manga pages like a gallery`.

---

### Task 5: Remove the design and plan docs

Once the user has tried it on their devices and the feature is accepted.

- [ ] **Step 1:** Delete `docs/superpowers/specs/2026-12-05-manga-gallery-zoom-design.md` and this plan; check nothing refers to them (`grep -r manga-gallery-zoom`).
- [ ] **Step 2: Commit**: `Delete the manga gallery zoom design and plan`.
