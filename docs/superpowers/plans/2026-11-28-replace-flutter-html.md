# Replace flutter_html Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Render dictionary definitions with `flutter_widget_from_html_core`
and remove `flutter_html`, `flutter_html_table`, `beautiful_soup_dart` and
`list_counter`, lifting the `html` pin.

**Architecture:** The structured content → HTML generation stays.
`DictionaryHtmlWidget` swaps flutter_html's `Html` for `HtmlWidget`; card
text (`getCustomDefinitionText`) stops using BeautifulSoup and
`list_counter` and walks the `package:html` DOM itself. List marker text in
both places comes from `WidgetFactory.getListMarkerText`.

**Tech Stack:** Flutter 3.47, `flutter_widget_from_html_core` ^0.17.4,
`html` (latest, unpinned), flutter_test.

**Spec:** `docs/superpowers/specs/2026-11-28-replace-flutter-html-design.md`

## Global Constraints

- Follow `CLAUDE.md`: barrel imports only (`package:yuuna/…`), `///` docs on
  every public member, British spelling, hand-format new code to match the
  file (do not run `dart format` on existing files), `flutter analyze`
  reports no issues (infos included), `flutter test` passes.
- `pubspec.yaml`: `flutter_widget_from_html_core: ^0.17.4` (approved by the
  user); `html` with no upper pin; remove `flutter_html`,
  `flutter_html_table`, `beautiful_soup_dart`, `list_counter`. Afterwards
  `pubspec.lock` contains none of those four nor `flutter_layout_grid`.
- Same look as today; no e-ink tuning, no visual redesign.
- Card text: square stays `▪ `, circle `◦ `, exactly as now; other list
  styles numbered by position via `WidgetFactory.getListMarkerText`; `none`
  gets no marker; a list with no style or an `ol` gets square instead of
  throwing.
- Link taps search the `query` parameter of a `?query=…` href, else the
  link's text.
- jj repo: commit with `jj describe -m "…"` then `jj new`; end each message
  with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. Do not
  move bookmarks, do not push.
- Shell traps: never pipe `flutter analyze` or `flutter test` into
  `tail` (it hides failures); use `command cp -f`/`command mv -f`.

## Review Focus

- Every styled container carries `font-size: medium` inline
  (`toInlineStyle`): it must render at the user's dictionary font size, not
  16. Test in Task 2.
- Links nested in spans (`<span><a><span lang="ja">…`) must stay underlined
  in the link colour: the e-ink theme depends on it. Existing test cases,
  kept in Task 2.
- A link whose text differs from its query (`?query=見る&wildcards=off`
  around `→見る`) must search `見る`; an `https://` link must search its
  text; a non-ASCII query must round-trip. Tests in Task 2.
- A `ul` without a style attribute, or an `ol`, must give card text instead
  of throwing. Test in Task 1.
- A table with `colspan`/`rowspan`, and a ruby, must render without
  throwing. Test in Task 2.

---

### Task 1: Card text without BeautifulSoup and list_counter

**Files:**
- Modify: `lib/src/dictionary/formats/yomichan_dictionary_format.dart:55-82`
- Modify: `lib/src/dictionary/structured_content.dart:1-3,482-484,534`
- Modify: `pubspec.yaml` (add `flutter_widget_from_html_core`, remove
  `beautiful_soup_dart`, `list_counter`)
- Test: `test/dictionary/formats/yomichan_dictionary_format_test.dart`

**Interfaces:**
- Produces: `static String listMarkerText(String listStyleType, int index)`
  on `StructuredContentStyle`: `'▪'` for `square`, `''`/unknown and `disc`;
  `'◦'` for `circle`; `''` for `none`; otherwise
  `WidgetFactory().getListMarkerText(listStyleType, index)` (e.g. `1.`,
  `ア、`). `static bool isValidListStyleType(String type)`: true for `disc`,
  `circle`, `square`, `none`, or when `getListMarkerText(type, 1)` is not
  empty. Task 2 does not depend on these, but `toInlineStyle` uses
  `isValidListStyleType` in place of `validListStyleTypes`.

- [ ] **Step 1: Write characterisation tests against the current code**

  New group `getCustomDefinitionText` calling
  `YomichanFormat.instance.getCustomDefinitionText(jsonEncode(content))`.
  Expected strings are whatever the current code returns: run, read, check
  they are plausible, paste them in. Cases:
  - plain string `"語"`;
  - spans and `br` (`[{"tag":"span","content":"a"},{"tag":"br"},"b"]`);
  - ruby (`{"tag":"ruby","content":["漢字",{"tag":"rt","content":"かんじ"}]}`);
  - a table with two cells (tables are kept: the `.map(remove)` line is a
    no-op);
  - a `ul` with `"style":{"listStyleType":"square"}` and two `li`;
  - the same with `circle`, and with no `listStyleType` (`disc` default →
    square);
  - a `ul` holding a `li` holding a nested `ul` (outer `li` is flattened).

  Do not add cases for `decimal`, kana or `none` here: their output changes
  in Step 3.

- [ ] **Step 2: Run the tests, they pass on the current code**

  Run: `flutter test test/dictionary/formats/yomichan_dictionary_format_test.dart`
  Expected: PASS. Commit: `Characterise the card text of structured content`.

- [ ] **Step 3: Add the tests for the new list behaviour**

  - `decimal` `ul` with three `li` `a`, `b`, `c` → lines `1. a`, `2. b`,
    `3. c` (marker, space, text, as the old `'$counter $text'`).
  - `katakana` → `ア、 a`, `イ、 b`.
  - `none` → `a`, `b` (no marker, no leading space).
  - a `ul` with no `style` at all (`{"tag":"ul","content":[…]}`) and an
    `ol` → square markers, no exception.
  - `StructuredContentStyle(listStyleType: 'katakana').toInlineStyle()`
    contains `list-style-type:katakana;`;
    `listStyleType: 'bogus'` → `list-style-type:square;`.

- [ ] **Step 4: Run them, they fail**

  Expected: FAIL (`0. a`, `0、 a`, `StateError`).

- [ ] **Step 5: Implement**

  - `pubspec.yaml`: add `flutter_widget_from_html_core: ^0.17.4` in
    alphabetical place; remove `beautiful_soup_dart` and `list_counter`;
    `flutter pub get`.
  - `StructuredContentStyle`: replace `validListStyleTypes` with
    `isValidListStyleType`, add `listMarkerText` (see Interfaces). Its
    `flutter_html` import was only for `ListStyleType`: replace it with
    `flutter_widget_from_html_core`.
  - `getCustomDefinitionText`: keep building the DOM from `toNode()`; for
    each `li`, the list type is the `list-style-type` of the nearest `ul`
    or `ol` ancestor's `style`, `square` when absent; the index is its
    1-based position among its parent's `li` children; set its text to
    `'$marker $text'`, or to `text` when the marker is empty for `none`.
    Delete the dead `table` line. Replace `BeautifulSoup(html).getText(
    separator: '\n')` by: serialise the body, re-parse it with
    `package:html`'s `parse`, and join the non-empty text nodes in document
    order with `'\n'` (that is what BeautifulSoup did; the re-parse keeps
    its handling of text inside tables).

- [ ] **Step 6: Run tests and analyze**

  Run: `flutter test` then `flutter analyze`
  Expected: all PASS, `No issues found!`. Commit:
  `Build card text without BeautifulSoup and list_counter`.

### Task 2: Render definitions with flutter_widget_from_html_core

**Files:**
- Modify: `lib/src/pages/implementations/dictionary_structured_content_page.dart`
- Modify: `pubspec.yaml` (remove `flutter_html`, `flutter_html_table`,
  unpin `html`, delete its pin comment)
- Modify: `docs/TOOLCHAIN.md:99` (delete the `html` row)
- Test: `test/pages/dictionary_structured_content_test.dart`

**Interfaces:**
- Consumes: nothing from Task 1.
- Produces:
  - `void normaliseDictionaryLinks(dom.Element root)`: sets every `a`'s
    `href` to `Uri(queryParameters: {'query': term}).toString()`, where
    `term` is the `query` parameter of the original href when it starts
    with `?` and has one, else the element's `text`. Called by
    `dictionaryEntryHtmlProvider` on the body before serialising.
  - `CustomStylesBuilder dictionaryCustomStyles({required Color linkColor,
    required Color borderColor})`, replacing `dictionaryHtmlStyle`: `a` →
    `color` (CSS of `linkColor`) and `text-decoration: underline`; `td`,
    `th` → `border: 0.3px solid <borderColor>`; `ul`, `li` → `padding: 0`.
    Keep the doc comment's reason for the underline (e-ink), minus the
    flutter_html remark.
  - `JidoujishoDictionaryImage({required DictionaryEntry entry, required
    Map<Object, String> attributes})`, same body, attributes instead of
    `ExtensionContext`.

- [ ] **Step 1: Rewrite the widget test against `HtmlWidget`**

  `pumpDefinition` pumps `HtmlWidget(html, textStyle: TextStyle(fontSize:
  16, color: Colors.green), customStylesBuilder: dictionaryCustomStyles(
  linkColor: Colors.black, borderColor: Colors.green))`. Keep the four link
  cases and the plain-text case with their assertions, but every link now
  has an `href` (the provider guarantees it), so `<a>語</a>` becomes
  `<a href="?query=語">語</a>` inside the bare and nested forms. Add:
  - `<span style="font-size:medium;">語</span>` with `fontSize: 20` →
    rendered `fontSize` is `20`;
  - a table with `colspan="2"` and `rowSpan="2"` cells, and a
    `<ruby>漢字<rt>かんじ</rt></ruby>`: pumps without exceptions
    (`tester.takeException()` is null) and both texts are found.

  New group `normaliseDictionaryLinks` (pure, on `dom.Element`s built with
  `package:html`):
  - `<a href="?query=見る&wildcards=off">→見る</a>` → query `見る`;
  - `<a href="https://example.com">外部</a>` → query `外部`;
  - `<a href="?query=%E8%AA%9E">x</a>` → query `語`;
  - assert through `Uri.parse(href).queryParameters['query']`.

- [ ] **Step 2: Run, it fails**

  Run: `flutter test test/pages/dictionary_structured_content_test.dart`
  Expected: FAIL (undefined `dictionaryCustomStyles`, `normaliseDictionaryLinks`).

- [ ] **Step 3: Implement**

  - `DictionaryHtmlWidget.build` returns `HtmlWidget(html, textStyle:
    TextStyle(fontSize: dictionaryFontSize, color: textColor),
    customStylesBuilder: dictionaryCustomStyles(…), customWidgetBuilder:
    …, onTapUrl: (url) { onSearch(Uri.parse(url).queryParameters['query']
    ?? ''); return true; })`. The `customWidgetBuilder` returns, for an
    `img` whose `src` starts with `jidoujisho://`,
    `InlineCustomWidget(child: JidoujishoDictionaryImage(…))`, else null.
  - `pubspec.yaml`: remove `flutter_html`, `flutter_html_table`; `html` →
    `^0.15.7` (no comment needed, nothing unusual); `flutter pub upgrade
    html`. Check `pubspec.lock` (Global Constraints).
  - `docs/TOOLCHAIN.md`: delete the `html` row; if the "Held back" table's
    intro or any other line mentions flutter_html, update it.

- [ ] **Step 4: Run tests, analyze, and confirm the release build compiles**

  Run: `flutter test`, `flutter analyze`, then
  `ANDROID_HOME=/home/blastrock/android/android-sdk-linux flutter build apk --debug`
  (only compiling catches a dependency importing a removed `html` internal).
  Expected: PASS, `No issues found!`, build succeeds. Commit:
  `Render definitions with flutter_widget_from_html_core`.

### Task 3: Device check

**Files:** whatever the fixes touch.

- [ ] **Step 1: Run on `emulator-5554`** (`flutter run`), import a Yomichan
  dictionary with structured content (ruby, tables, images, links,
  numbered/kana lists) and look words up from a book. Compare with the
  previous build where unsure (`jj new` on the parent, build, compare).
  Check:
  - definition text colour and size follow the theme and the dictionary
    font size setting;
  - links in the link colour and underlined, in the E-ink theme too;
  - tapping a link searches its query;
  - tables have thin borders; ruby sits above its base; images load at the
    same size, centred;
  - lists: markers visible, no extra indentation compared with before (if
    `padding: 0` hides FWFH's markers, use the smallest padding showing
    them);
  - selecting text in a definition and pressing Search starts a lookup;
    Copy and Share work;
  - a card made from the entry has the meaning text of Task 1.

- [ ] **Step 2: Fix anything found**, with a test where the fix is in pure
  code. Re-run `flutter test` and `flutter analyze`. Commit each fix.

- [ ] **Step 3: Report to the user** with screenshots of a rich entry in
  the Light and E-ink themes. Once they accept, delete the spec and this
  plan (`docs/superpowers/`) in a commit
  `Remove the flutter_html replacement design and plan`; nothing may link
  to them.
