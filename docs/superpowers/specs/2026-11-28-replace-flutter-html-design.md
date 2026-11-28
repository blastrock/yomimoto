# Replace flutter_html with flutter_widget_from_html_core

## Intent

`flutter_html` and `flutter_html_table` (Sub6Resources) are abandoned: last
release 3.0.0 in March 2025, no push since. They hold `html` below 0.15.7
(flutter_html imports an internal of `html` that 0.15.7 removed), and bring
`list_counter` (same author, last release 2022). `beautiful_soup_dart` (last
release 2022) is stale too. Remove all four and lift the `html` pin. `html`
itself is maintained by the Dart team and stays: the Forvo and Bing
enhancements scrape real web pages with it, and the new renderer uses it.

## Goals

- Dictionary definitions render through `flutter_widget_from_html_core`
  (0.17.4, 2026-09-08, github.com/daohoangson/flutter_widget_from_html;
  approved by the user).
- `flutter_html`, `flutter_html_table`, `beautiful_soup_dart` and the
  transitive `list_counter` and `flutter_layout_grid` are gone from
  `pubspec.lock`; `html` is on its latest release with no upper pin.
- Same look as today (my call: no rendering change was asked for): text
  colour and font size from the theme and the `dictionaryFontSize`
  preference, links in `appColors.dictionaryLink` and underlined (the e-ink
  theme relies on it), tables with thin borders in the text colour, lists
  without extra padding, `jidoujisho://` images loaded from the dictionary's
  resource directory at the same size.
- Selecting text in a definition still starts a recursive lookup through
  `DictionarySelectionDelegate`. This is the load-bearing path.
- Card text from `getCustomDefinitionText` stays the same.

## Non-goals

- No change to `StructuredContent` → HTML generation beyond what the swap
  needs; no direct-to-widget renderer; no WebView.
- No visual redesign, no e-ink tuning.

## Approaches considered

- **flutter_widget_from_html_core** (picked): maintained, fewer
  dependencies than flutter_html, handles ruby, tables with colspan/rowspan,
  inline CSS and Flutter text selection natively. Small change, mostly in
  `dictionary_structured_content_page.dart`.
- **Render `StructuredContent` straight to widgets**: no HTML round trip and
  full control, but 500–700 lines, with ruby, table spans and selection to
  build by hand. Not worth it for a dependency swap.
- **WebView**: one per definition is too heavy in a scrolling result list and
  needs selection rebuilt in JS; one for the whole result is a redesign of
  the dictionary popup.

## Design

- `DictionaryHtmlWidget` builds a `HtmlWidget` from the same cached HTML
  (`dictionaryEntryHtmlProvider`). Styles move from flutter_html's
  `Map<String, Style>` to `customStylesBuilder` (CSS per element) and the
  `textStyle` parameter; images go through `customWidgetBuilder` on `img`,
  reusing `JidoujishoDictionaryImage` (taking the element's attributes
  instead of flutter_html's `ExtensionContext`).
- **Link taps** (my call, check it): flutter_html searched the link's text
  (`attributes['query']` is never set). `onTapUrl` only receives the URL, so
  the search uses the `query` parameter of the link's `?query=…` href, as
  Yomitan does, and falls back to the link's text when there is none. The
  fallback needs the text in the URL or a small widget-factory hook: the
  builder's choice.
- `StructuredContentStyle.validListStyleTypes` no longer comes from
  flutter_html's `ListStyleType`: it becomes the types the new renderer
  draws (`circle`, `square`, `none`, and every type
  `getListMarkerText` knows); `disc` and unknown types still become
  `square`.
- `getCustomDefinitionText` walks the `package:html` DOM itself instead of
  using BeautifulSoup and `list_counter`. Its output is pinned by
  characterisation tests written against the current code *before* the swap
  (list markers, `<br>`, nested blocks). Note: the
  `querySelectorAll('table').map((e) => e.remove())` line is a no-op (the
  lazy `map` is never iterated), so tables are kept in card text today; my
  call is to keep that output and delete the dead line.
- **List markers in card text** (decided by the user): today every item gets
  the marker for count 0, so only `square` (`▪ `) and `circle` (`◦ `) are
  right; numbered lists give `0. ` on every item, kana lists `0、`, CJK
  lists `〇、`/`零、`, and `none` gives `0. `. Square and circle stay exactly as
  they are; every other style is numbered by the item's position, with the
  marker text from the new package's public
  `WidgetFactory.getListMarkerText(type, index)`, and `none` gets no marker.
  A list whose `ul` has no style, or an `ol`, throws `StateError` today
  (`firstWhere` without `orElse`); it gets `square` instead (my call).
- `test/pages/dictionary_structured_content_test.dart` is rewritten against
  the new widget, keeping its cases (link colour and underline, plain text).
- `docs/TOOLCHAIN.md` loses the `html` pin row; `pubspec.yaml` comments
  updated.

## Left to the builder

- Exact mapping of each old style to CSS, and how margins/padding match.
- How the link-text fallback is wired.
- Device check on the emulator: a Yomichan dictionary with ruby, tables,
  images and links; selection lookup; link taps; e-ink theme underline.
