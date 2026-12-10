# Tap Highlight Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A tap highlights the looked-up word without selecting it, in both readers.

**Architecture:** Each reader page's `highlight` command registers ranges in `CSS.highlights` instead of setting the selection; a `::highlight()` rule colours them. The Dart pages drop their context-menu workaround.

**Tech Stack:** TypeScript/Svelte and Playwright (`../ebook-reader-lite`), plain JS/CSS (`assets/manga-reader/`), Flutter.

**Spec:** `docs/superpowers/specs/2026-12-10-tap-highlight-design.md`

## Global Constraints

- Both `PROTOCOL_VERSION`s stay unchanged (ttu: 6).
- Without `CSS.highlights`, `highlight` and `clearSelection` must not throw, and nothing gets selected.
- Every `::highlight()` rule stands alone, never in a selector list: an old WebView drops the whole list.
- Both repos are jj: `jj describe -m … && jj new`; move no bookmark, push nothing. Commit messages end with the session's attribution lines.
- In the fork, run `pnpm eslint .` from its root, the rest from `apps/web`.

## Review Focus

1. Long-pressing a word while another is highlighted: menu actions use the selection only (Task 1 test).
2. A WebView without the API: the tap still looks up, no error (Task 1 test, Task 2 check).
3. A highlight whose length runs past its paragraph: clipped (Task 1 test).
4. Manga, changing bubble or page while a word is highlighted: the old bubble keeps no colour (Task 2 check).
5. Manga, tapping a word while the user has a selection: the selection goes, as today (Task 2 check).

---

### Task 1: Highlight in the novel reader (ebook-reader-lite)

**Files:**
- Modify: `apps/web/src/lib/host/host-lookup.ts`, `apps/web/src/lib/host/host-styles.ts`, `apps/web/e2e/fixture-book.ts`
- Create: `apps/web/e2e/highlight.spec.ts`

**Interfaces:**
- Produces: host commands `highlight({start, length})` and `clearSelection()`, unchanged in shape; the highlight's registry name `ttu-host-lookup`.

- [ ] **Step 1: Add the word to the fixture**, after every position the other specs pin:

```ts
CHAPTER_2[12] = `重い荷物を<ruby>背負<rt>せお</rt></ruby>う人がいた。${FILLER}`;
```

- [ ] **Step 2: Write `highlight.spec.ts`**, with `positions.spec.ts`'s setup and `errors` check, for both view modes. Open the book with peek 4167 (chapter 2). Helpers:

```ts
const highlighted = (page: Page) =>
  page.evaluate(() =>
    [...(CSS.highlights.get('ttu-host-lookup') ?? [])].map((range) => range.toString()).join('')
  );
const selected = (page: Page) => page.evaluate(() => window.getSelection()!.toString());
const command = (page: Page, name: string, args = {}) =>
  page.evaluate(([name, args]) => window.ttuHost![name](args), [name, args] as const);
```

Tests (`tap` is `tapCharacter(page, '背負', index)`):

| Test | Actions | Assertions |
|---|---|---|
| a tapped word is highlighted, not selected | tap 0; `highlight {start: tap.offset, length: 3}` | highlighted `背負う` (no せお); selected `''` |
| another character of the highlighted word can be tapped | as above; tap 1; `highlight {start: tap.offset, length: 2}` | second tap's offset is the first's + 1; highlighted `負う` |
| clearSelection removes the highlight and the selection | tap 0, highlight 3, select `人がいた` by a Range; `clearSelection` | highlighted `''`; selected `''` |
| the user's selection stands apart from the highlight | tap 0, highlight 3, select `人がいた` by a Range | `getSelectedText` is `人がいた`; highlighted `背負う` |
| a highlight past the paragraph's end is clipped | tap 0; `highlight {start: tap.offset, length: 10000}` | highlighted equals `tap.text.slice(tap.offset)` |
| without the API nothing is highlighted or selected | before load, `Object.defineProperty(CSS, 'highlights', { value: undefined })`; tap 0; highlight 3; `clearSelection` | neither command rejects; selected `''` after each |

- [ ] **Step 3: Run to see it fail.** In `apps/web`: `pnpm build && pnpm test:e2e highlight`. Expected: FAIL, nothing in the registry.

- [ ] **Step 4: Implement.** In `host-lookup.ts`, replace `locate` with `rangesOf(map: ParagraphMap, start: number, end: number): Range[]`: one range per text node the span overlaps, since `nodes` already leaves furigana out. `highlight` registers them as `new Highlight(...ranges)`; `clearSelection` also deletes the entry. In `host-styles.ts`, add beside `::selection`, as its own rule:

```css
.ttu-host ::highlight(ttu-host-lookup) {
  color: white;
  background-color: rgba(255, 0, 0, 0.6);
}
```

- [ ] **Step 5: Run everything.** In `apps/web`: `pnpm build && pnpm test:e2e`; at the root: `pnpm eslint .`. Expected: all pass.

- [ ] **Step 6: Commit** in the fork: `feat(host): highlight the tapped word without selecting it`.

### Task 2: Highlight in the manga reader

**Files:**
- Modify: `assets/manga-reader/reader.js`, `assets/manga-reader/reader.css`

**Interfaces:**
- Produces: `mokuroHost.highlight({start, length})`, `clearSelection()`, `clearOverlay()`, unchanged in shape; registry name `mokuro-host-lookup`.

- [ ] **Step 1: Implement.**
  - `highlight` registers its range; a new `clearHighlight()` deletes the entry.
  - `hideBlock`, `clearSelection` and `clearOverlay` call `clearHighlight`.
  - `onTap` on text removes any selection, which `highlight` used to do.
  - CSS, as its own rule, with no `color` (older WebViews may not resolve `var()` there, and the shown block's is right already):

```css
.block ::highlight(mokuro-host-lookup) {
  background-color: rgba(128, 128, 255, 0.45);
}
```

- [ ] **Step 2: Check in a browser.** The page's input code has no committed tests, so drive `?debug=1` from a Playwright script in the scratchpad, using the fork's Playwright. Volume: two pages, the first with the blocks 背負う and 人. Check:
  - Tap 背, `highlight {start: 0, length: 3}`: highlighted 背負う, selection empty.
  - Tap 負: a `tap` event with offset 1; `highlight {start: 1, length: 2}`: highlighted 負う.
  - Tap 人, and separately `nextPage`: registry empty.
  - Select 背負う by a Range, tap 人: selection empty.
  - `CSS.highlights` undefined: the commands resolve, selection empty.
  - A screenshot shows the word coloured.

- [ ] **Step 3: Run** `node --test test/manga_reader/*.test.mjs`. Expected: PASS.

- [ ] **Step 4: Commit**: `Highlight the tapped manga word without selecting it`.

### Task 3: Drop the context-menu workaround in the app

**Files:**
- Modify: `lib/src/pages/implementations/reader_ttu_source_page.dart`, `lib/src/pages/implementations/reader_mokuro_source_page.dart`, `lib/src/media/sources/ttu_bridge.dart`, `lib/src/media/sources/mokuro_bridge.dart`, `CLAUDE.md`

**Interfaces:**
- Consumes: both bridges' `highlight` and `clearSelection`, from Tasks 1 and 2.

- [ ] **Step 1: Both pages:** delete `emptyContextMenu` and `_highlight`; call `_bridge?.highlight(...)` directly.
- [ ] **Step 2: Both bridges:** the doc comments say `highlight` highlights, and `clearSelection` removes the highlight and any selection.
- [ ] **Step 3: `CLAUDE.md`:** replace the ttu quirk "Tapping another word while one is highlighted…" with a Reader internals note: the tapped word is a CSS custom highlight (WebView 105+), never a selection, so a tap inside it still reaches the page.
- [ ] **Step 4: Run** `flutter analyze && flutter test`. Expected: no issues, all pass.
- [ ] **Step 5: Device check** with `tool/fetch_ttu.sh --local ../ebook-reader-lite`, on the `Pixel_9` emulator: in a novel and a manga, tap a word, then a character inside it (new lookup, no menu); long press (handles and menu); close the popup (highlight gone).
- [ ] **Step 6: Commit**: `Stop hiding the selection menu around a highlight`.

### Task 4: Release and pin

**Files:**
- Modify: `tool/ttu.lock`
- Delete: this plan and its spec

- [ ] **Step 1: Tag** Task 1's commit `v4.4.1` in the fork, then ask the user to push the commit and the tag. Wait for the release.
- [ ] **Step 2: Pin** with `tool/fetch_ttu.sh --update v4.4.1`; commit `tool/ttu.lock`: `Update ttu to v4.4.1`.
- [ ] **Step 3: Delete** both documents; commit: `Remove the tap highlight design and plan`.
