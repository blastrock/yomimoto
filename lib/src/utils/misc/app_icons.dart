import 'package:flutter/material.dart';

/// The icons of the things the app shows in more than one place: each is
/// defined here only, so changing one changes it everywhere. A thing shown
/// both filled and outlined, like a home tab, has both here.
class AppIcons {
  AppIcons._();

  /// The novels: the ttu reader and its library.
  static const IconData novels = Icons.menu_book;

  /// [novels], outlined.
  static const IconData novelsOutlined = Icons.menu_book_outlined;

  /// The manga: the mokuro reader and its library.
  static const IconData manga = Icons.photo_album;

  /// [manga], outlined.
  static const IconData mangaOutlined = Icons.photo_album_outlined;

  /// The dictionary, and the imported dictionaries.
  static const IconData dictionary = Icons.article;

  /// [dictionary], outlined.
  static const IconData dictionaryOutlined = Icons.article_outlined;

  /// The stash of saved words.
  static const IconData stash = Icons.bookmarks;

  /// [stash], outlined.
  static const IconData stashOutlined = Icons.bookmarks_outlined;

  /// The card creator.
  static const IconData cardCreator = Icons.note_add;

  /// [cardCreator], outlined.
  static const IconData cardCreatorOutlined = Icons.note_add_outlined;

  /// Exporting a card to AnkiDroid.
  static const IconData exportCard = Icons.send;

  /// The app's settings.
  static const IconData appSettings = Icons.settings_outlined;

  /// A reader's own settings.
  static const IconData readerSettings = Icons.settings;
}
