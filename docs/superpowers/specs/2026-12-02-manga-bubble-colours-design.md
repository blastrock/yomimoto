# Manga bubbles stay black on white

## Intent

In the manga reader, a shown bubble (highlighted text) is drawn black on white
in the light theme but white on black in the dark theme. Manga is always printed
black on white, so the bubble should match the page it covers whatever the theme.

## Goals

- A shown bubble, and the selected text inside it, are black text on a white
  background in every app theme (Light, Dark, E-ink).

## Non-goals

- The empty space around the spread (`--background`, the bands left when the
  spread's shape differs from the screen's) keeps following the theme: white in
  light, black in dark. Decided by the user.
- No change to the `theme` page parameter, the bridge or its protocol version.

## Approaches

- **CSS only (picked).** `assets/manga-reader/reader.css` already defines the
  overlay colours as constants on `:root`; the dark block overrides them. Remove
  the override so only `--background` varies with the theme.
- **Colours sent by the app over the bridge.** Rejected: a protocol change for
  values that never vary.

## Design

In `reader.css`, drop `--overlay-background` and `--overlay-text` from
`:root[data-theme='dark']`. The selection tint (`rgba(128, 128, 255, 0.45)`)
stays as it is; on white it is the same tint the light theme already shows.

## Verification

Manual: the debug page (`?debug=1&theme=dark`) in a desktop browser, or a
device in the dark theme. Show a bubble and select text in it: white
background, black text, dark margins around the spread. The page has no
automated tests.
