import 'package:flutter/material.dart';
import 'package:yuuna/media.dart';

/// Names for the colours the app's widgets use, each defined from a role of
/// the theme's [ColorScheme], except the chips' and the book's. Read them
/// with [AppColorsTheme.appColors].
@immutable
class AppColors extends ThemeExtension<AppColors> {
  /// Create the colours for one theme.
  const AppColors({
    required this.searchBarBackground,
    required this.searchBarBackdrop,
    required this.dictionaryCard,
    required this.dictionaryPopup,
    required this.imagePlaceholder,
    required this.quickActionBackground,
    required this.nestedChipBackground,
    required this.ttu,
    required this.dictionaryLink,
    this.chipBackground,
    this.chipForeground,
    this.nestedChipForeground,
  });

  /// The colours of a theme whose colour scheme is [scheme], and whose book
  /// colours are [ttu].
  AppColors.fromScheme(
    ColorScheme scheme, {
    required this.ttu,
    Color? quickActionBackground,
    this.nestedChipBackground = const Color(0xFFEF5350),
    this.chipBackground,
    this.chipForeground,
    this.nestedChipForeground,
  })  : searchBarBackground = scheme.surfaceContainer,
        searchBarBackdrop = scheme.surface,
        dictionaryCard = scheme.surfaceContainerLow,
        dictionaryPopup = scheme.surfaceContainer,
        imagePlaceholder = scheme.surfaceContainerHighest,
        quickActionBackground = quickActionBackground ??
            scheme.onSurface.withValues(alpha: 0.05),
        dictionaryLink = scheme.primary;

  /// Colours for the light theme, whose colour scheme is [scheme].
  AppColors.light(ColorScheme scheme)
      : this.fromScheme(scheme, ttu: TtuColours.light);

  /// Colours for the dark theme, whose colour scheme is [scheme].
  AppColors.dark(ColorScheme scheme)
      : this.fromScheme(scheme, ttu: TtuColours.black);

  /// Colours for the e-ink theme, whose colour scheme is [scheme]: chips are
  /// black and white, and quick actions have no tint.
  AppColors.eink(ColorScheme scheme)
      : this.fromScheme(
          scheme,
          ttu: TtuColours.eink,
          quickActionBackground: Colors.transparent,
          nestedChipBackground: Colors.white,
          chipBackground: Colors.black,
          chipForeground: Colors.white,
          nestedChipForeground: Colors.black,
        );

  /// Background of the search bars and the home tab headers.
  final Color searchBarBackground;

  /// Backdrop behind an open search bar on the Dictionary tab.
  final Color searchBarBackdrop;

  /// Background of each dictionary entry, before the entry opacity is
  /// applied.
  final Color dictionaryCard;

  /// Background of the reader's dictionary popup, before the popup opacity
  /// is applied.
  final Color dictionaryPopup;

  /// Filler for an empty image: a slot in the creator's image carousel, or a
  /// cover or picture not loaded yet.
  final Color imagePlaceholder;

  /// Tint behind the icon of a dictionary quick action.
  final Color quickActionBackground;

  /// Background of a chip nested in a chip, like a dictionary's frequencies.
  final Color nestedChipBackground;

  /// The colours of the book in the ttu reader.
  final TtuColours ttu;

  /// Background of every chip. If null, each chip keeps its own colour.
  final Color? chipBackground;

  /// Text colour of every chip. If null, each chip keeps its own colour.
  final Color? chipForeground;

  /// Text colour of a nested chip. If null, it is that of its chip.
  final Color? nestedChipForeground;

  /// Colour of the links in a definition.
  final Color dictionaryLink;

  @override
  AppColors copyWith({
    Color? searchBarBackground,
    Color? searchBarBackdrop,
    Color? dictionaryCard,
    Color? dictionaryPopup,
    Color? imagePlaceholder,
    Color? quickActionBackground,
    Color? nestedChipBackground,
    TtuColours? ttu,
    Color? chipBackground,
    Color? chipForeground,
    Color? nestedChipForeground,
    Color? dictionaryLink,
  }) {
    return AppColors(
      searchBarBackground: searchBarBackground ?? this.searchBarBackground,
      searchBarBackdrop: searchBarBackdrop ?? this.searchBarBackdrop,
      dictionaryCard: dictionaryCard ?? this.dictionaryCard,
      dictionaryPopup: dictionaryPopup ?? this.dictionaryPopup,
      imagePlaceholder: imagePlaceholder ?? this.imagePlaceholder,
      quickActionBackground:
          quickActionBackground ?? this.quickActionBackground,
      nestedChipBackground: nestedChipBackground ?? this.nestedChipBackground,
      ttu: ttu ?? this.ttu,
      chipBackground: chipBackground ?? this.chipBackground,
      chipForeground: chipForeground ?? this.chipForeground,
      nestedChipForeground: nestedChipForeground ?? this.nestedChipForeground,
      dictionaryLink: dictionaryLink ?? this.dictionaryLink,
    );
  }

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null) {
      return this;
    }

    return AppColors(
      searchBarBackground:
          Color.lerp(searchBarBackground, other.searchBarBackground, t)!,
      searchBarBackdrop:
          Color.lerp(searchBarBackdrop, other.searchBarBackdrop, t)!,
      dictionaryCard: Color.lerp(dictionaryCard, other.dictionaryCard, t)!,
      dictionaryPopup: Color.lerp(dictionaryPopup, other.dictionaryPopup, t)!,
      imagePlaceholder:
          Color.lerp(imagePlaceholder, other.imagePlaceholder, t)!,
      quickActionBackground:
          Color.lerp(quickActionBackground, other.quickActionBackground, t)!,
      nestedChipBackground:
          Color.lerp(nestedChipBackground, other.nestedChipBackground, t)!,
      ttu: t < 0.5 ? ttu : other.ttu,
      chipBackground: t < 0.5 ? chipBackground : other.chipBackground,
      chipForeground: t < 0.5 ? chipForeground : other.chipForeground,
      nestedChipForeground:
          t < 0.5 ? nestedChipForeground : other.nestedChipForeground,
      dictionaryLink: Color.lerp(dictionaryLink, other.dictionaryLink, t)!,
    );
  }
}

/// Access to [AppColors] from a theme.
extension AppColorsTheme on ThemeData {
  /// The theme's [AppColors]. Every theme built by the app carries them.
  AppColors get appColors => extension<AppColors>()!;
}
