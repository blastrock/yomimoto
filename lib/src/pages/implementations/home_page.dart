import 'dart:async';

import 'package:flutter/material.dart';
import 'package:yuuna/language.dart';
import 'package:yuuna/media.dart';
import 'package:yuuna/pages.dart';
import 'package:yuuna/preferences.dart';
import 'package:yuuna/utils.dart';

/// Appears at startup as the portal from which a user may select media and
/// broadly select their activity of choice. The page characteristically has
/// an [AppBar] and a [BottomNavigationBar].
class HomePage extends BasePage {
  /// Construct an instance of the [HomePage].
  const HomePage({
    super.key,
  });

  @override
  BasePageState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends BasePageState<HomePage>
    with WidgetsBindingObserver {
  late final List<Widget> tabBodies;
  late final List<BottomNavigationBarItem> navBarItems;
  late final PageController _pageController;

  String get appName => appModel.packageInfo.appName;
  String get appVersion => appModel.packageInfo.version;

  int get currentHomeTabIndex =>
      appModel.preferences.get(Preferences.currentHomeTabIndex);

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    /// Populate and define the tabs and their respective content bodies based
    /// on the home tabs specified and ordered by [AppModel]. As [ref.watch]
    /// cannot be used here, [ref.read] is used instead, via [appModelNoUpdate].
    tabBodies = List.unmodifiable(appModelNoUpdate.tabs.values
        .map((homeTab) => _KeepAlive(child: homeTab.home)));
    navBarItems = List.unmodifiable(
      appModelNoUpdate.tabs.values.map(
        (homeTab) => BottomNavigationBarItem(
          activeIcon: Icon(homeTab.icon),
          icon: Icon(homeTab.outlinedIcon),
          label: t[homeTab.uniqueKey],
        ),
      ),
    );

    _pageController = PageController(
      initialPage:
          appModelNoUpdate.preferences.get(Preferences.currentHomeTabIndex),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (appModel.preferences.get(Preferences.firstTimeSetup)) {
        await appModel.preferences.set(Preferences.firstTimeSetup, false);
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pageController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (AppLifecycleState.resumed == state) {
      /// Keep the search database ready.
      debugPrint('Lifecycle Resumed');
      appModel.searchDictionary(
        searchTerm: JapaneseLanguage.helloWorld,
        searchWithWildcards: false,
        useCache: false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        appBar: buildAppBar(),
        body: SafeArea(
          child: buildBody(),
        ),
        bottomNavigationBar: buildBottomNavigationBar(),
      ),
    );
  }

  PreferredSizeWidget? buildAppBar() {
    return AppBar(
      leading: buildLeading(),
      title: buildTitle(),
      actions: buildActions(),
      titleSpacing: 8,
    );
  }

  Widget buildBody() {
    return PageView(
      controller: _pageController,
      onPageChanged: onPageChanged,
      children: tabBodies,
    );
  }

  Widget? buildBottomNavigationBar() {
    return BottomNavigationBar(
      type: BottomNavigationBarType.fixed,
      onTap: switchTab,
      currentIndex: currentHomeTabIndex,
      items: navBarItems,
      selectedFontSize: textTheme.labelSmall!.fontSize!,
      unselectedFontSize: textTheme.labelSmall!.fontSize!,
    );
  }

  Future<void> switchTab(int index) async {
    HomeTab homeTab = appModelNoUpdate.tabs.values.toList()[index];
    /// During a slide the current tab is the one passed halfway, which may
    /// not be the one the slide stops at: only a settled tab is re-tapped.
    if (_pageController.page == index.toDouble()) {
      if (homeTab is DictionaryTab) {
        homeTab.searchBarController.close();
      }

      if (homeTab.scrollController.hasClients) {
        if (homeTab.scrollController.offset > 5000) {
          homeTab.scrollController.jumpTo(0);
        } else {
          unawaited(homeTab.scrollController.animateTo(
            0,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeInOut,
          ));
        }
      }
    } else {
      await _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  /// Makes the tab at [index] the current one, whether it was reached by a
  /// swipe or by a tap on the bottom bar.
  Future<void> onPageChanged(int index) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await appModel.preferences.set(Preferences.currentHomeTabIndex, index);
    setState(() {});

    HomeTab homeTab = appModelNoUpdate.tabs.values.toList()[index];
    if (homeTab is DictionaryTab && appModel.shouldRefreshTabs) {
      appModel.shouldRefreshTabs = false;
      homeTab.refreshTab();
    }
  }

  Widget? buildLeading() {
    return ListenableBuilder(
      listenable: appModel.incognitoNotifier,
      builder: (context, _) {
        return Padding(
          padding: const EdgeInsets.only(left: Spacing.normal),
          child: Image.asset('assets/meta/icon.png'),
        );
      },
    );
  }

  Widget buildTitle() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          appName,
          style: textTheme.titleLarge,
        ),
        const SizedBox(width: Spacing.extraSmall),
        Text(
          appVersion,
          style: textTheme.labelSmall!.copyWith(
            letterSpacing: 0,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  List<Widget> buildActions() {
    return [
      buildStashButton(),
      buildCreatorButton(),
      buildSettingsButton(),
    ];
  }

  Widget buildStashButton() {
    return JidoujishoIconButton(
      tooltip: t.stash,
      icon: AppIcons.stashOutlined,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (context) => const StashPage(),
        ),
      ),
    );
  }

  Widget buildCreatorButton() {
    return JidoujishoIconButton(
      tooltip: t.card_creator,
      icon: AppIcons.cardCreatorOutlined,
      onTap: () => appModel.openCreator(
        ref: ref,
      ),
    );
  }

  Widget buildSettingsButton() {
    return JidoujishoIconButton(
      tooltip: t.settings,
      icon: AppIcons.appSettings,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (context) => const SettingsPage(),
        ),
      ),
    );
  }
}

/// Keeps a home tab's body alive while another tab is shown, so it keeps its
/// state, scroll position included.
class _KeepAlive extends StatefulWidget {
  const _KeepAlive({required this.child});

  final Widget child;

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
