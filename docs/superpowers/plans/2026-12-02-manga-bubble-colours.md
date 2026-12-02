# Manga Bubble Colours Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Shown manga bubbles are black text on white in every app theme.

**Architecture:** The manga reader page's overlay colours become theme-independent constants on `:root`; only `--background` keeps a dark override.

**Tech Stack:** Hand-written CSS in `assets/manga-reader/`.

**Spec:** `docs/superpowers/specs/2026-12-02-manga-bubble-colours-design.md`

## Global Constraints

- The space around the spread (`--background`) keeps following the theme: `#ffffff` light, `#000000` dark.
- No change to the `theme` page parameter, `reader.js`, the bridge or its protocol version.
- The selection tint stays `rgba(128, 128, 255, 0.45)`.

## Review Focus

- Dark theme, bubble shown by tap: white background, black text.
- Dark theme, text selected inside a shown bubble (the lookup highlight): black text on the tint over white, not over black.
- E-ink theme (sent as `light` or `dark` by brightness): same as above.
- Light theme: unchanged.
- Dark theme, letterbox bands around the spread: still black.

---

### Task 1: Theme-independent overlay colours

**Files:**
- Modify: `assets/manga-reader/reader.css:10-14`

**Interfaces:**
- Consumes: nothing.
- Produces: `--overlay-background: #ffffff` and `--overlay-text: #000000`, defined only on `:root`.

- [ ] **Step 1: Remove the overlay overrides**

In `:root[data-theme='dark']`, delete the `--overlay-background` and `--overlay-text` lines, leaving only `--background: #000000;`. Update the comment at the top of the file only if it states the overlay follows the theme (it does not today).

- [ ] **Step 2: Check the overlay variables are no longer overridden**

Run: `grep -n "overlay" assets/manga-reader/reader.css`
Expected: the two definitions in `:root` (lines 6-7) and the uses in `.block.shown` and `.block ::selection`; none inside the dark block.

- [ ] **Step 3: Verify by hand in a desktop browser**

Serve a directory holding `manga/` (a copy of `assets/manga-reader/`) and `volume/` (a `volume.mokuro` and its `images/`) with `python3 -m http.server`, open `/manga/index.html?debug=1&theme=dark`, tap a bubble and select text in it.
Expected: every Review Focus line for the dark theme holds. Then `theme=light`: unchanged. If no volume is at hand, say so and leave this check to the user on a device.

- [ ] **Step 4: Commit**

```bash
jj describe -m "Keep manga bubbles black on white in every theme"
jj new
```

### Task 2: Remove the design and plan

- [ ] **Step 1:** Delete `docs/superpowers/specs/2026-12-02-manga-bubble-colours-design.md` and this plan, and commit (`jj describe -m "Delete the manga bubble colours design and plan"`, `jj new`).
