import 'package:flutter/material.dart';
import 'package:yuuna/media.dart';
import 'package:yuuna/pages.dart';
import 'package:yuuna/utils.dart';

/// A template for a single home tab's body content in the main menu.
/// Has a header which shows the current selected media source and its
/// actions.
abstract class BaseTabPage extends BasePage {
  /// Create an instance of this tab page.
  const BaseTabPage({
    super.key,
  });

  @override
  BaseTabPageState<BaseTabPage> createState();
}

/// A base class for providing all tabs in the main menu. In large part, this
/// was implemented to define shortcuts for common lengthy methods across UI
/// code.
abstract class BaseTabPageState<T extends BaseTabPage> extends BasePageState {
  @override
  void initState() {
    super.initState();
    homeTab.tabRefreshNotifier.addListener(refresh);
  }

  /// Refresh this tab.
  void refresh() {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      mediaSource.buildHistoryPage(),
      buildHeader(),
    ]);
  }

  /// Each tab in the home page is a [HomeTab].
  HomeTab get homeTab;

  /// This tab seen as the media source it is. Only valid for a [homeTab]
  /// that is one -- the dictionary tab is not, and overrides every member
  /// that reads this.
  MediaSource get mediaSource => homeTab as MediaSource;

  /// The header at the top of the tab body: the icon and name of the
  /// [MediaSource] backing this tab, and its actions.
  Widget buildHeader() {
    final textStyle = textTheme.titleMedium?.copyWith(color: theme.hintColor);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Container(
        height: JidoujishoSearchBar.height,
        color: theme.appColors.searchBarBackground,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            Icon(
              mediaSource.icon,
              size: textTheme.titleLarge?.fontSize,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                mediaSource.sourceName,
                style: textStyle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            ...mediaSource.getActions(
              context: context,
              ref: ref,
              appModel: appModel,
            ),
          ],
        ),
      ),
    );
  }
}
