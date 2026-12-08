import 'dart:async';

import 'package:flutter/material.dart';
import 'package:yuuna/dictionary.dart';
import 'package:yuuna/media.dart';
import 'package:yuuna/pages.dart';
import 'package:yuuna/preferences.dart';
import 'package:yuuna/utils.dart';

/// The body content for the Dictionary tab in the main menu.
class HomeDictionaryPage extends BaseTabPage {
  /// Create an instance of this page.
  const HomeDictionaryPage({super.key});

  @override
  BaseTabPageState<BaseTabPage> createState() => _HomeDictionaryPageState();
}

class _HomeDictionaryPageState<T extends BaseTabPage> extends BaseTabPageState {
  @override
  HomeTab get homeTab => DictionaryTab.instance;

  DictionarySearchResult? _result;

  bool _isSearching = false;

  JidoujishoSearchBarController get _searchBar =>
      DictionaryTab.instance.searchBarController;

  @override
  void initState() {
    super.initState();
    appModelNoUpdate.dictionarySearchAgainNotifier.addListener(searchAgain);
    appModelNoUpdate.dictionaryEntriesNotifier.addListener(() {
      if (_searchBar.isClosed) {
        if (!appModel.isMediaOpen &&
            DictionaryTab.instance ==
                appModel.tabs.values.toList()[appModel.preferences
                    .get(Preferences.currentHomeTabIndex)]) {
          if (mounted) {
            setState(() {});
          }
        }
      }
    });
  }

  @override
  void dispose() {
    super.dispose();
  }

  bool get shouldPlaceholderBeShown => appModel.dictionaryHistory.isEmpty;

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      if (shouldPlaceholderBeShown)
        buildPlaceholder()
      else
        buildDictionaryHistory(),
      buildSearchBar(),
    ]);
  }

  /// This is shown as the body when [shouldPlaceholderBeShown] is true.
  Widget buildPlaceholder() {
    return Center(
      child: JidoujishoPlaceholderMessage(
        icon: homeTab.outlinedIcon,
        message: t.info_empty_home_tab,
      ),
    );
  }

  Widget buildDictionaryHistory() {
    return RawScrollbar(
      thumbVisibility: true,
      thickness: 3,
      controller: DictionaryTab.instance.scrollController,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: Spacing.normal,
        ),
        child: DictionaryHistoryPage(
          onSearch: onSearch,
          onShare: onShare,
        ),
      ),
    );
  }

  /// The search bar at the top of the tab body. While open, its body takes
  /// the place of the dictionary history.
  Widget buildSearchBar() {
    return JidoujishoSearchBar(
      controller: _searchBar,
      hint: t.search_ellipsis,
      bodyBuilder: buildSearchBody,
      backgroundColor: theme.appColors.searchBarBackground,
      backdropColor: theme.appColors.searchBarBackdrop,
      progress: _isSearching,
      debounceDelay: searchDebounceDelay,
      onQueryChanged: onQueryChanged,
      onSubmitted: search,
      onOpenChanged: (_) => setState(() {}),
      leading: ({required isOpen}) => [
        if (isOpen) buildBackButton() else buildDictionaryButton(),
      ],
      trailing: ({required isOpen}) => [
        if (!isOpen) buildClearButton(),
        if (isOpen) buildSearchClearButton(),
        JidoujishoSearchClearButton(
          controller: _searchBar,
          size: textTheme.titleLarge?.fontSize,
        ),
      ],
    );
  }

  /// Closes the search bar.
  Widget buildBackButton() {
    return JidoujishoIconButton(
      size: textTheme.titleLarge?.fontSize,
      tooltip: t.back,
      icon: Icons.arrow_back,
      onTap: _searchBar.close,
    );
  }

  void searchAgain() {
    _result = null;
    search(_searchBar.query);
  }

  Duration get historyDelay => const Duration(milliseconds: 500);

  void onQueryChanged(String query) {
    if (!appModel.preferences.get(Preferences.autoSearch)) {
      return;
    }

    if (mounted) {
      search(query);
    }
  }

  bool _showMore = false;
  String lastQuery = '';

  Future<void> search(
    String query, {
    int? overrideMaximumTerms,
  }) async {
    if (lastQuery == query && overrideMaximumTerms == null) {
      return;
    } else {
      lastQuery = query;
    }

    overrideMaximumTerms ??= appModel.preferences.get(Preferences.maximumTerms);

    if (mounted) {
      setState(() {
        _isSearching = true;
      });
    }

    try {
      _result = await appModel.searchDictionary(
        searchTerm: query,
        searchWithWildcards: true,
        overrideMaximumTerms: overrideMaximumTerms,
      );
    } finally {
      if (_result != null) {
        if (query == _searchBar.query) {
          if (mounted) {
            setState(() {
              _isSearching = false;
              _showMore = _result!.headings.length < overrideMaximumTerms!;
            });
          }
          Future.delayed(historyDelay, () async {
            if (query == _searchBar.query) {
              await appModel.addToSearchHistory(
                searchTerm: _searchBar.query,
              );
              if (_result!.headings.isNotEmpty) {
                await appModel.addToDictionaryHistory(
                  result: _result!,
                  searchWithWildcards: true,
                );
              }
            }
          });
        }
      }
    }
  }

  Widget buildDictionaryButton() {
    return JidoujishoIconButton(
      size: textTheme.titleLarge?.fontSize,
      tooltip: t.dictionaries,
      icon: AppIcons.dictionary,
      onTap: appModel.showDictionaryMenu,
    );
  }

  Widget buildClearButton() {
    return JidoujishoIconButton(
      size: textTheme.titleLarge?.fontSize,
      tooltip: t.clear_dictionary_title,
      icon: Icons.delete_sweep,
      onTap: showDeleteDictionaryHistoryPrompt,
    );
  }

  Widget buildSearchClearButton() {
    return JidoujishoIconButton(
      size: textTheme.titleLarge?.fontSize,
      tooltip: t.clear_search_title,
      icon: Icons.manage_search,
      onTap: showDeleteSearchHistoryPrompt,
    );
  }

  Future<void> showDeleteSearchHistoryPrompt() async {
    Widget alertDialog = AlertDialog(
      title: Text(t.clear_search_title),
      content: Text(
        t.clear_search_description,
      ),
      actions: <Widget>[
        TextButton(
          child: Text(
            t.dialog_clear,
            style: TextStyle(
              color: theme.colorScheme.primary,
            ),
          ),
          onPressed: () async {
            await appModel.clearSearchHistory();
            if (!mounted) {
              return;
            }
            _searchBar.clear();

            setState(() {});
            Navigator.pop(context);
          },
        ),
        TextButton(
          child: Text(t.dialog_cancel),
          onPressed: () => Navigator.pop(context),
        ),
      ],
    );

    await showDialog(
      context: context,
      builder: (context) => alertDialog,
    );
  }

  Future<void> showDeleteDictionaryHistoryPrompt() async {
    Widget alertDialog = AlertDialog(
      title: Text(t.clear_dictionary_title),
      content: Text(
        t.clear_dictionary_description,
      ),
      actions: <Widget>[
        TextButton(
          child: Text(
            t.dialog_clear,
            style: TextStyle(
              color: theme.colorScheme.primary,
            ),
          ),
          onPressed: () async {
            Navigator.pop(context);
            await appModel.clearDictionaryHistory();

            setState(() {});
          },
        ),
        TextButton(
          child: Text(t.dialog_cancel),
          onPressed: () => Navigator.pop(context),
        ),
      ],
    );

    await showDialog(
      context: context,
      builder: (context) => alertDialog,
    );
  }

  Widget buildSearchBody(BuildContext context) {
    if (appModel.dictionaries.isEmpty) {
      return buildImportDictionariesPlaceholderMessage();
    }
    if (_searchBar.query.isEmpty) {
      if (appModel.getSearchHistory().isEmpty) {
        return buildEnterSearchTermPlaceholderMessage();
      } else {
        return JidoujishoSearchHistory(
          onSearchTermSelect: (searchTerm) {
            setState(() {
              _searchBar.query = searchTerm;
              search(searchTerm);
              FocusManager.instance.primaryFocus?.unfocus();
            });
          },
          onUpdate: () {
            setState(() {});
          },
        );
      }
    }
    if (_isSearching) {
      if (_result != null && _result!.headings.isNotEmpty) {
        return buildSearchResult();
      } else {
        return const SizedBox.shrink();
      }
    }

    if (_result == null || _result!.headings.isEmpty) {
      return buildNoSearchResultsPlaceholderMessage();
    }

    return buildSearchResult();
  }

  Widget buildSearchResult() {
    return DictionaryResultPage(
      onSearch: onSearch,
      onShare: onShare,
      result: _result!,
      footerWidget: footerWidget,
    );
  }

  Widget? get footerWidget {
    if (_showMore) {
      return null;
    }

    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.all(Spacing.small),
        child: Tooltip(
          message: t.show_more,
          child: InkWell(
            onTap: _isSearching
                ? null
                : () {
                    search(
                      _searchBar.query,
                      overrideMaximumTerms:
                          _result!.headings.length +
                              appModel.preferences
                                  .get(Preferences.maximumTerms),
                    );
                  },
            child: Container(
              color: Theme.of(context)
                  .colorScheme
                  .onSurface
                  .withValues(alpha: 0.05),
              width: double.maxFinite,
              child: Padding(
                padding: const EdgeInsets.all(Spacing.normal),
                child: Text(
                  t.show_more,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: (textTheme.labelMedium?.fontSize)! * 0.9,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget buildEnterSearchTermPlaceholderMessage() {
    return Center(
      child: JidoujishoPlaceholderMessage(
        icon: Icons.search,
        message: t.enter_search_term,
      ),
    );
  }

  Widget buildImportDictionariesPlaceholderMessage() {
    return Center(
      child: JidoujishoPlaceholderMessage(
        icon: homeTab.outlinedIcon,
        message: t.dictionaries_menu_empty,
      ),
    );
  }

  Widget buildNoSearchResultsPlaceholderMessage() {
    return Center(
      child: JidoujishoPlaceholderMessage(
        icon: Icons.search_off,
        message: t.no_search_results,
      ),
    );
  }
}
