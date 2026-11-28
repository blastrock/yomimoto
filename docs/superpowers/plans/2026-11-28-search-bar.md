# In-house Search Bar Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace `material_floating_search_bar_2` with a small search bar of our own built on Flutter's `SearchBar`, then delete the vendored package.

**Architecture:** One component file holds a controller (open/closed state, text, focus), the bar widget (bar on top, a caller-built body under it while open) and a shared search/clear button. The dictionary tab and the recursive dictionary page use it; the Novels and Manga tabs get a plain header row instead. Each task leaves the app compiling and `flutter analyze` clean.

**Tech Stack:** Flutter (Material `SearchBar`, `PopScope`), `flutter_test` widget tests, jj.

**Spec:** `docs/superpowers/specs/2026-11-28-search-bar-design.md`

## Global Constraints

- No new dependencies.
- Import barrels only (`package:yuuna/utils.dart`, …), never `lib/src/` files; the new component file gets an `export` line in `lib/utils.dart`.
- `public_member_api_docs`: every public class, member and getter gets a `///` comment.
- Format new code by hand to match the surrounding file; do not run `dart format` on existing files.
- British spelling (`initialise`, `behaviour`).
- `flutter analyze` reports no issues, infos included, at the end of every task.
- No new animations: nothing in the bar animates.
- Bar look: height 48, square corners, elevation 0, horizontal margin 6 on each side, inner horizontal padding 12, query and hint in `textTheme.titleMedium` (hint in `theme.hintColor`), icons at `textTheme.titleLarge!.fontSize`.
- Progress line: `LinearProgressIndicator`, 2.75 high, `colorScheme.primary`, along the bottom edge inside the bar.
- Commit each task with `jj describe -m "<message>"` then `jj new`, ending the message with the session's attribution lines. Do not push or move bookmarks.

## Review Focus

- Typing and then closing before the debounce fires must not deliver the stale query afterwards: only `''` arrives. (Task 1 test.)
- Disposing the bar with a debounce pending must not call `onQueryChanged` later. (Task 1 test.)
- `open()` on an open bar and `close()` on a closed one change nothing and notify no one, so re-tapping the Dictionary tab while closed, or tapping the open bar, has no side effect. (Task 1 test.)
- Opening the dictionary search, switching to Novels and pressing system back closes the hidden search instead of leaving the app, as today (the tab stays mounted in the `IndexedStack`). (Task 2 device check.)
- In a stack of recursive dictionary pages, system back closes exactly one page. (Task 3 device check.)

---

### Task 1: The search bar component

**Files:**
- Create: `lib/src/utils/components/jidoujisho_search_bar.dart`
- Modify: `lib/utils.dart` (add the export after `jidoujisho_search_history.dart`)
- Test: `test/utils/jidoujisho_search_bar_test.dart`

**Interfaces:**
- Produces, all in `jidoujisho_search_bar.dart`:

```dart
class JidoujishoSearchBarController extends ChangeNotifier {
  JidoujishoSearchBarController({bool isOpen = false});
  final TextEditingController textController;
  final FocusNode focusNode;
  String get query;
  set query(String value);   // replaces the text, cursor at the end
  bool get isOpen;
  bool get isClosed;         // !isOpen
  void open();               // no-op when open; else open, request focus, notify
  void close();              // no-op when closed; else unfocus, clear text, close, notify
  void toggle();             // close() when open, open() when closed
  void clear();              // empties the text; open state unchanged
}

class JidoujishoSearchBar extends StatefulWidget {
  const JidoujishoSearchBar({
    required this.controller,
    required this.hint,
    required this.bodyBuilder,          // WidgetBuilder, built only while open
    this.leading = noActions,           // List<Widget> Function(bool isOpen)
    this.trailing = noActions,          // List<Widget> Function(bool isOpen)
    this.backgroundColor,               // the bar
    this.backdropColor,                 // behind the body; null is transparent
    this.progress = false,
    this.debounceDelay = Duration.zero,
    this.onQueryChanged,                // ValueChanged<String>?
    this.onSubmitted,                   // ValueChanged<String>?
    this.onOpenChanged,                 // ValueChanged<bool>?
    super.key,
  });
  static const double height = 48;
  static List<Widget> noActions(bool isOpen) => const [];
}

class JidoujishoSearchClearButton extends StatelessWidget {
  const JidoujishoSearchClearButton({required this.controller, this.size, super.key});
}
```

Layout of `JidoujishoSearchBar`: `PopScope(canPop: controller.isClosed, onPopInvokedWithResult: if not popped, controller.close())` around `SizedBox.expand(Stack(...))`. While open, the Stack's first child is `Positioned.fill(ColoredBox(backdropColor ?? transparent, Padding(top: height, bodyBuilder(context))))`. On top, the bar: a Flutter `SearchBar` wired to `textController` and `focusNode`, `onTap: controller.open`, `textInputAction: TextInputAction.search`, the Global Constraints look (`constraints` min = max height 48, `RoundedRectangleBorder()`, elevation 0, transparent `surfaceTintColor` and `shadowColor`), `leading` as a `Row(mainAxisSize: min)` of `leading(isOpen)`, `trailing: trailing(isOpen)`, and the progress line positioned at its bottom when `progress`. The closed Stack must not take taps outside the bar.

The state listens to `controller` (rebuild, then `onOpenChanged?.call(isOpen)` when it changed) and to `textController`. When the text (not just the selection) changes, the pending debounce `Timer` is cancelled. An empty text calls `onQueryChanged('')` at once; otherwise a new `Timer(debounceDelay)` calls it with the text. Cancel the timer and remove the listeners in `dispose`; handle a swapped controller in `didUpdateWidget`. The widget does not own the controller.

`JidoujishoSearchClearButton` is a `ValueListenableBuilder` on `textController`: with an empty query, a `JidoujishoIconButton(Icons.search, tooltip: t.search, onTap: controller.toggle)`, otherwise `JidoujishoIconButton(Icons.clear, tooltip: t.clear, onTap: controller.clear)`.

- [ ] **Step 1: Write the failing tests**

Pump each case in `MaterialApp(home: Scaffold(body: JidoujishoSearchBar(...)))` with `hint: 'Search'` and `bodyBuilder: (_) => const Text('body')`, unless the case says otherwise.

```dart
test('open and close notify once and close clears the query', () {
  final c = JidoujishoSearchBarController();
  var notified = 0;
  c.addListener(() => notified++);
  c.open(); c.open();
  expect(c.isOpen, isTrue); expect(notified, 1);
  c.query = 'abc';
  c.close(); c.close();
  expect(c.isClosed, isTrue); expect(c.query, ''); expect(notified, 2);
});

test('clear empties the query and keeps the bar open', () {
  final c = JidoujishoSearchBarController(isOpen: true)..query = 'abc';
  c.clear();
  expect(c.query, ''); expect(c.isOpen, isTrue);
});

testWidgets('the body shows only while open', (tester) async {
  // closed: find.text('body') findsNothing, find.text('Search') findsOneWidget
  // tap find.byType(SearchBar): body findsOneWidget, controller.isOpen,
  // controller.focusNode.hasFocus, onOpenChanged received [true]
});

testWidgets('leading and trailing are built for the open state', (tester) async {
  // leading: (open) => [Text(open ? 'back' : 'dict')]
  // closed: 'dict' found, 'back' not; after controller.open() + pump: the reverse
});

testWidgets('starting open shows the body without focusing', (tester) async {
  // JidoujishoSearchBarController(isOpen: true): body found, focusNode.hasFocus false
});

testWidgets('system back closes an open bar instead of popping', (tester) async {
  // push a MaterialPageRoute holding the bar over a home Text('home'),
  // controller.open(); await tester.binding.handlePopRoute(); pump:
  // bar still on screen, controller.isClosed, onOpenChanged got [true, false];
  // handlePopRoute() again: Text('home') found
});

testWidgets('queries are debounced, empty ones are not', (tester) async {
  // debounceDelay: 250 ms, onQueryChanged records calls
  // enterText 'a', pump 100 ms, enterText 'ab': calls empty
  // pump 250 ms: calls == ['ab']
  // controller.clear(); pump(): calls == ['ab', '']
});

testWidgets('closing before the debounce fires delivers only the empty query', (tester) async {
  // open, enterText 'ab', controller.close(), pump 300 ms: calls == ['']
});

testWidgets('disposing with a debounce pending calls nothing', (tester) async {
  // enterText 'ab', pumpWidget(const SizedBox()), pump 300 ms: calls empty
});

testWidgets('the progress line shows only while searching', (tester) async {
  // progress: false: LinearProgressIndicator findsNothing; true: findsOneWidget
});

testWidgets('the search/clear button clears a query and toggles an empty bar', (tester) async {
  // trailing: (_) => [JidoujishoSearchClearButton(controller: c)]
  // empty: Icons.search shown; tap: c.isOpen; tap again: c.isClosed
  // open, c.query = 'x', pump: Icons.clear shown; tap: c.query == '', c.isOpen
});
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `flutter test test/utils/jidoujisho_search_bar_test.dart`
Expected: compilation failure, `JidoujishoSearchBarController` not found.

- [ ] **Step 3: Implement the component and add the barrel export**

- [ ] **Step 4: Run the tests and analysis**

Run: `flutter test test/utils/jidoujisho_search_bar_test.dart && flutter analyze`
Expected: all tests pass; `No issues found!`

- [ ] **Step 5: Commit**

`jj describe -m "Add an in-house search bar built on SearchBar"` then `jj new`.

### Task 2: The home tabs

**Files:**
- Modify: `lib/src/media/home_tab.dart` (drop `floatingSearchBarController` and the package import)
- Modify: `lib/src/media/tabs/dictionary_tab.dart` (gains `final JidoujishoSearchBarController searchBarController`)
- Modify: `lib/src/pages/implementations/home_page.dart` (`switchTab`)
- Modify: `lib/src/pages/base_tab_page.dart`
- Modify: `lib/src/media/media_source.dart`, `lib/src/media/source_types/reader_media_source.dart`
- Modify: `lib/src/media/sources/reader_ttu_source.dart`, `lib/src/media/sources/reader_mokuro_source.dart`
- Modify: `lib/src/pages/implementations/home_dictionary_page.dart`

**Interfaces:**
- Consumes: Task 1's `JidoujishoSearchBar`, `JidoujishoSearchBarController`, `JidoujishoSearchClearButton`.
- Produces: `DictionaryTab.instance.searchBarController`; `BaseTabPageState.buildHeader()`; `MediaSource` without `implementsSearch` or `onSearchBarTap`.

- [ ] **Step 1: Reader tabs get a header row**

In `BaseTabPageState`, `build` becomes `Stack([mediaSource.buildHistoryPage(), buildHeader()])`. `Widget buildHeader()` is a non-interactive row in the bar's look (Global Constraints, `theme.appColors.searchBarBackground`), aligned to the top: `Icon(mediaSource.icon)`, 8 of space, `Expanded(Text(mediaSource.sourceName))` in the hint style with one line and an ellipsis, then `...mediaSource.getActions(...)`. Delete `buildFloatingSearchBar`, `_isSearchBarFocused`, `onFocusChanged`, `buildSearchBarBody`, `buildSourceIcon` and `buildBackButton`, and fix the class doc that mentions the floating search bar.

- [ ] **Step 2: Remove the search hooks from media sources**

Delete `MediaSource.implementsSearch` (field and constructor parameter) and `onSearchBarTap`, the `super.implementsSearch` parameter in `ReaderMediaSource`, and the `implementsSearch: false` arguments in both reader sources. Each `FloatingSearchBarAction(showIfOpened: …, child: X)` in `reader_ttu_source.dart` and `reader_mokuro_source.dart` becomes `X`. Update the `getActions` doc to "header actions".

- [ ] **Step 3: Move the controller to the dictionary tab**

Drop `floatingSearchBarController` from `HomeTab` and add a documented `searchBarController` to `DictionaryTab`. In `HomePage.switchTab`, the re-tap branch closes it only `if (homeTab is DictionaryTab)`.

- [ ] **Step 4: The dictionary tab uses the new bar**

In `_HomeDictionaryPageState`, rename `buildFloatingSearchBar` to `buildSearchBar` and `buildFloatingSearchBody(context, transition)` to `buildSearchBody(BuildContext context)`. Neither overrides anything now, so remove their `@override`. Replace every `homeTab.floatingSearchBarController` with `DictionaryTab.instance.searchBarController`. The bar:

- `hint: t.search_ellipsis`
- `backgroundColor: theme.appColors.searchBarBackground`, `backdropColor: theme.appColors.searchBarBackdrop`
- `progress: _isSearching`, `debounceDelay: searchDebounceDelay`
- `onQueryChanged`, `onSubmitted: search`
- `onOpenChanged: (_) => setState(() {})`, which replaces `onFocusChanged` and `_lastOpenedState` (delete both)
- `leading: (open) => [open ? back button : buildDictionaryButton()]`, where the back button is `JidoujishoIconButton(Icons.arrow_back, tooltip: t.back)` calling `close()`
- `trailing: (open) => [if (!open) buildClearButton(), if (open) buildSearchClearButton(), JidoujishoSearchClearButton(...)]`

Delete `buildSearchButton`, and remove the `FloatingSearchBarAction` wrappers from the remaining buttons.

- [ ] **Step 5: Analyse and test**

Run: `flutter analyze && flutter test`
Expected: `No issues found!`; all tests pass. (`recursive_dictionary_page.dart` still uses the package, which is still installed.)

- [ ] **Step 6: Check on a device**

Build and install (`flutter run --release` or the debug equivalent), then check:
- the Novels and Manga headers show the icon, name and buttons, and the buttons work;
- the Dictionary tab opens on tap with the keyboard, searches as you type, shows the progress line, and closes with the back arrow, system back and a re-tap of the tab, with the query cleared;
- picking a search history term hides the keyboard but keeps the search open;
- the review case: open the dictionary search, switch to Novels, press system back, and the app stays open.

- [ ] **Step 7: Commit**

`jj describe -m "Use the in-house search bar on the home tabs"` then `jj new`.

### Task 3: The recursive dictionary page

**Files:**
- Modify: `lib/src/pages/implementations/recursive_dictionary_page.dart`

**Interfaces:**
- Consumes: Task 1's component.

- [ ] **Step 1: Switch the page over**

- `_controller` becomes `JidoujishoSearchBarController(isOpen: true)`, disposed in `dispose`.
- `initState` keeps `_controller.query = widget.searchTerm` and its post-frame work, minus `_controller.open()` and the 50 ms unfocus, which the unfocused open start replaces.
- The bar: `hint: t.search_ellipsis`, `backgroundColor: theme.appColors.searchBarBackground`, no backdrop, `progress: _isSearching`, `debounceDelay: searchDebounceDelay`, `onQueryChanged`, `onSubmitted: search`.
- `onOpenChanged: (open) { if (!open) Navigator.pop(context); }`
- `leading: (_) => [buildBackButton()]`, `trailing: (_) => [buildCreatorButton(), JidoujishoSearchClearButton(...)]`.
- Rename the body builder as in Task 2.
- Delete `buildSearchButton`, and also `buildSearchClearButton` and `showDeleteSearchHistoryPrompt`, which nothing references; check with grep before deleting.
- Remove the remaining `FloatingSearchBarAction` wrappers and the package import.

- [ ] **Step 2: Analyse and test**

Run: `flutter analyze && flutter test`
Expected: `No issues found!`; all tests pass.

- [ ] **Step 3: Check on a device**

Select a word in a book: the page opens on its results with no keyboard flash; editing the query searches again; the creator button works; the search icon on an empty query closes the page. The review case: look up a word from the results to stack a second page, and system back closes only that one.

- [ ] **Step 4: Commit**

`jj describe -m "Use the in-house search bar on the recursive dictionary page"` then `jj new`.

### Task 4: Remove the package

**Files:**
- Modify: `pubspec.yaml` (delete the `material_floating_search_bar_2` entry and its comment, lines 43–47), `pubspec.lock`
- Delete: `vendor/material_floating_search_bar_2/`

- [ ] **Step 1: Remove it**

Delete the entry, run `rm -r vendor/material_floating_search_bar_2`, then `flutter pub get`.

- [ ] **Step 2: Confirm nothing refers to it**

Run: `grep -rn "material_floating_search_bar\|FloatingSearch" lib test pubspec.yaml pubspec.lock docs/TOOLCHAIN.md DEBT.md CLAUDE.md`
Expected: no output. `vendor/README.md` keeps its historical sentence about `material_floating_search_bar`, which is still true.

- [ ] **Step 3: Check the generated files and run the full suite**

Run: `dart run build_runner build --delete-conflicting-outputs && jj diff --stat && flutter analyze && flutter test`
Expected: the diff lists only `pubspec.yaml`, `pubspec.lock` and the deleted vendor files (no generated file changes); `No issues found!`; all tests pass.

- [ ] **Step 4: Commit**

`jj describe -m "Drop the vendored material_floating_search_bar_2"` then `jj new`.
