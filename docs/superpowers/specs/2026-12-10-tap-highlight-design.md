# Highlight the tapped word without selecting it

**Why.** A tap marks the looked-up word with a real text selection. Tapping C
in ABCDE selects CDE; tapping D then lands inside the selection, so Android
shows the selection menu instead of looking D up.

**What.** In both readers, a tap highlights the word without selecting it, so
any character can be tapped next. A long press still selects, with Android's
handles and menu. The highlight goes when the popup closes.

**Non-goals.** No change to the selection menu, the popup, the "Highlight text
on tap" settings, or what a tap does while the user's own selection is up.

## Approaches

- **CSS Custom Highlight API (chosen).** The browser paints registered ranges
  with the text: nothing is selected, the DOM is unchanged, and layout and
  scrolling need no work.
- **Drop the selection as the next tap starts.** Handles and menu may flash.
- **Wrap the word in `<span>`s.** Works on any WebView, but splits the text
  nodes ttu computes positions from, and moves manga's placed lines. The
  fallback to reach for if the Supernote's WebView proves too old.
- **Draw boxes over the word.** They have to follow scrolling and layout.

## Design

- Same colours as today; furigana is left uncoloured in novels.
- `clearSelection` clears both the highlight and any selection.
- WebView below 105 lacks the API: the lookup works, nothing is highlighted.
- No message changes shape, so both protocol versions stay.
- The app stops emptying the context menu around a highlight.
- ttu's "Selection to Bookmark" no longer sees a tapped word, only a long press.
- Novel side: ebook-reader-lite v4.4.1, tagged locally, pushed by the user.
- Test: tap 背 of 背負う (with furigana), then 負, for 負う.
