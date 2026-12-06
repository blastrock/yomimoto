# Home Tab Swipe Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Swiping left or right on the home page moves between the Novels, Manga and Dictionary tabs, with the page following the finger.

**Architecture:** `HomePage` replaces its `IndexedStack` with a `PageView` driven by a `PageController`. `onPageChanged` becomes the single place a tab change takes effect; bottom bar taps animate the controller. Each tab body is wrapped in a private keep-alive widget so it keeps its state off-screen.

**Tech Stack:** Flutter (`PageView`, `PageController`, `AutomaticKeepAliveClientMixin`), no new dependency.

**Spec:** `docs/superpowers/specs/2026-12-06-home-tab-swipe-design.md`

## Global Constraints

- No new dependency.
- No wrap-around past the first or last tab.
- The slide stays animated (no e-ink tuning).
- `flutter analyze` must report no issues, infos included; `public_member_api_docs` applies to any public member.
- Format new code by hand to match `home_page.dart`; do not run `dart format` on it.
- Spelling is British (`initialise`, …).

## Review Focus

1. **Tabs not yet visited are built lazily.** `PageView` builds only the shown page, so at startup the other two tabs do not exist until first reached. That is safe: their notifiers (`tabRefreshNotifier`, `dictionarySearchAgainNotifier`) only refresh pages already built, and a page built later reads current state. Check by deleting a dictionary while on Novels, then swiping to Dictionary: its history is empty.
2. **Kept state across switches.** Scroll a library down, swipe away and back: the position is unchanged. Open the Dictionary search with a query, swipe away and back: query and results are still there.
3. **Keyboard on leaving the Dictionary tab.** With the search field focused, swiping to another tab must not leave the keyboard up over Novels or Manga: `onPageChanged` unfocuses the primary focus (my call, consistent with the page's existing tap-to-unfocus).
4. **Re-tapping the current tab** still closes the Dictionary search and scrolls to top, and does not move the page.
5. **Dictionary refresh after opening media.** `AppModel` sets `shouldRefreshTabs` when media is opened from a non-Dictionary tab; reaching Dictionary by swipe must run `refreshTab()` exactly as a bar tap does.

None of these can be unit-tested (the page needs `AppModel` and a device); each is a line in Task 1's manual check.

---

### Task 1: Swipeable home tabs

**Files:**
- Modify: `lib/src/pages/implementations/home_page.dart`

**Interfaces:**
- Consumes: `Preferences.currentHomeTabIndex` (`Preference<int>`), `AppModel.shouldRefreshTabs`, `HomeTab.refreshTab()`, `DictionaryTab.searchBarController.close()`, `HomeTab.scrollController`.
- Produces: nothing used elsewhere; `currentHomeTabIndex` keeps its meaning for `AppModel` and `HomeDictionaryPage`, which read it.

- [ ] **Step 1: Add the controller to `_HomePageState`**

`late final PageController _pageController`, created in `initState` with `initialPage: currentHomeTabIndex`, disposed in `dispose`.

- [ ] **Step 2: Add the private `_KeepAlive` widget at the bottom of the file**

`class _KeepAlive extends StatefulWidget` taking `final Widget child`; its state mixes in `AutomaticKeepAliveClientMixin`, returns `true` from `wantKeepAlive`, and calls `super.build(context)` before returning `widget.child`. `tabBodies` wraps each `homeTab.home` in it.

- [ ] **Step 3: `buildBody` returns the `PageView`**

`PageView(controller: _pageController, onPageChanged: onPageChanged, children: tabBodies)`. Default physics: on Android it stops at the first and last tab with the platform's overscroll effect.

- [ ] **Step 4: Add `Future<void> onPageChanged(int index)` and rework `switchTab(int index)`**

`onPageChanged`: unfocus `FocusManager.instance.primaryFocus`, write `currentHomeTabIndex`, `setState`, then the Dictionary refresh block moved verbatim from `switchTab`'s `else` branch.

`switchTab`: the same-tab branch is unchanged; the other branch becomes `_pageController.animateToPage(index, duration: const Duration(milliseconds: 300), curve: Curves.easeInOut)` and nothing else (the preference is written by `onPageChanged`).

- [ ] **Step 5: Analyze**

Run: `flutter analyze`
Expected: `No issues found!`

- [ ] **Step 6: Manual check on a device or emulator**

Run: `flutter run`, then verify:
- dragging slowly follows the finger and springs back if released before halfway; a flick switches;
- swiping right on Novels and left on Dictionary does nothing beyond the edge glow;
- the bar highlights the new tab as the page passes halfway; tapping a bar item slides there (Novels → Dictionary passes Manga);
- Review Focus 1 to 5 above;
- killing and relaunching the app opens on the last tab reached by swipe.

- [ ] **Step 7: Commit**

```bash
jj describe -m "Swipe between the home tabs

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01HHbqLP7LDsQa87spUJy2uR"
jj new
```

### Task 2: Remove the design and plan

**Files:**
- Delete: `docs/superpowers/specs/2026-12-06-home-tab-swipe-design.md`
- Delete: `docs/superpowers/plans/2026-12-06-home-tab-swipe.md`

- [ ] **Step 1: Delete both files and check nothing refers to them**

Run: `grep -rn "home-tab-swipe" --exclude-dir=.git --exclude-dir=.jj .`
Expected: no output.

- [ ] **Step 2: Commit**

```bash
jj describe -m "Remove the home tab swipe design and plan

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01HHbqLP7LDsQa87spUJy2uR"
jj new
```
