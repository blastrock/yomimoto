import 'package:flutter/material.dart';
import 'package:yuuna/media.dart';
import 'package:yuuna/pages.dart';
import 'package:yuuna/utils.dart';

/// Home tab that encapsulates dictionary search results.
class DictionaryTab extends HomeTab {
  /// Initialise this home tab.
  DictionaryTab._privateConstructor()
      : super(
          uniqueKey: 'dictionary',
          icon: AppIcons.dictionary,
          outlinedIcon: AppIcons.dictionaryOutlined,
        );

  /// Get the singleton instance of this home tab.
  static DictionaryTab get instance => _instance;

  static final DictionaryTab _instance =
      DictionaryTab._privateConstructor();

  /// The search bar controller of this tab's page.
  final JidoujishoSearchBarController searchBarController =
      JidoujishoSearchBarController();

  @override
  Widget get home => const HomeDictionaryPage();
}
