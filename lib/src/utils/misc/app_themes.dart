import 'package:flutter/material.dart';
import 'package:yuuna/language.dart';
import 'package:yuuna/utils.dart';

/// The themes the app can show.
abstract final class AppThemes {
  /// Get the app-wide text style.
  static TextStyle get _textStyle => TextStyle(
    fontFeatures: const [FontFeature('liga', 0)],
    locale: JapaneseLanguage.locale,
    textBaseline: JapaneseLanguage.textBaseline,
  );

  /// This override is a workaround required to theme the app-wide [TextTheme]
  /// based on the [Locale] and [TextBaseline] of the active target language.
  static TextTheme get _textTheme => TextTheme(
    displayLarge: _textStyle,
    displayMedium: _textStyle,
    displaySmall: _textStyle,
    headlineLarge: _textStyle,
    headlineMedium: _textStyle,
    headlineSmall: _textStyle,
    titleLarge: _textStyle,
    titleMedium: _textStyle,
    titleSmall: _textStyle,
    bodyLarge: _textStyle,
    bodyMedium: _textStyle,
    bodySmall: _textStyle,
    labelLarge: _textStyle,
    labelMedium: _textStyle,
    labelSmall: _textStyle,
  );

  /// The colours of the light theme.
  static ColorScheme lightScheme() {
    return const ColorScheme(
      brightness: Brightness.light,
      primary: Color(0xff5e5791),
      surfaceTint: Color(0xff5e5791),
      onPrimary: Color(0xffffffff),
      primaryContainer: Color(0xffe5deff),
      onPrimaryContainer: Color(0xff463f77),
      secondary: Color(0xff2f6a43),
      onSecondary: Color(0xffffffff),
      secondaryContainer: Color(0xffb2f1c0),
      onSecondaryContainer: Color(0xff13512d),
      tertiary: Color(0xff894a69),
      onTertiary: Color(0xffffffff),
      tertiaryContainer: Color(0xffffd8e7),
      onTertiaryContainer: Color(0xff6d3350),
      error: Color(0xffba1a1a),
      onError: Color(0xffffffff),
      errorContainer: Color(0xffffdad6),
      onErrorContainer: Color(0xff93000a),
      surface: Color(0xfffcf8ff),
      onSurface: Color(0xff1c1b20),
      onSurfaceVariant: Color(0xff48464f),
      outline: Color(0xff78767f),
      outlineVariant: Color(0xffc9c5d0),
      shadow: Color(0xff000000),
      scrim: Color(0xff000000),
      inverseSurface: Color(0xff313036),
      inversePrimary: Color(0xffc8bfff),
      primaryFixed: Color(0xffe5deff),
      onPrimaryFixed: Color(0xff1a1249),
      primaryFixedDim: Color(0xffc8bfff),
      onPrimaryFixedVariant: Color(0xff463f77),
      secondaryFixed: Color(0xffb2f1c0),
      onSecondaryFixed: Color(0xff00210e),
      secondaryFixedDim: Color(0xff96d5a6),
      onSecondaryFixedVariant: Color(0xff13512d),
      tertiaryFixed: Color(0xffffd8e7),
      onTertiaryFixed: Color(0xff380724),
      tertiaryFixedDim: Color(0xfffeb0d2),
      onTertiaryFixedVariant: Color(0xff6d3350),
      surfaceDim: Color(0xffddd8e0),
      surfaceBright: Color(0xfffcf8ff),
      surfaceContainerLowest: Color(0xffffffff),
      surfaceContainerLow: Color(0xfff7f2fa),
      surfaceContainer: Color(0xfff1ecf4),
      surfaceContainerHigh: Color(0xffebe6ee),
      surfaceContainerHighest: Color(0xffe5e1e9),
    );
  }

  /// The colours of the dark theme.
  static ColorScheme darkScheme() {
    return const ColorScheme(
      brightness: Brightness.dark,
      primary: Color(0xffc8bfff),
      surfaceTint: Color(0xffc8bfff),
      onPrimary: Color(0xff30285f),
      primaryContainer: Color(0xff463f77),
      onPrimaryContainer: Color(0xffe5deff),
      secondary: Color(0xff96d5a6),
      onSecondary: Color(0xff00391b),
      secondaryContainer: Color(0xff13512d),
      onSecondaryContainer: Color(0xffb2f1c0),
      tertiary: Color(0xfffeb0d2),
      onTertiary: Color(0xff521d39),
      tertiaryContainer: Color(0xff6d3350),
      onTertiaryContainer: Color(0xffffd8e7),
      error: Color(0xffffb4ab),
      onError: Color(0xff690005),
      errorContainer: Color(0xff93000a),
      onErrorContainer: Color(0xffffdad6),
      surface: Color(0xff000000),
      onSurface: Color(0xffe5e1e9),
      onSurfaceVariant: Color(0xffc9c5d0),
      outline: Color(0xff928f99),
      outlineVariant: Color(0xff48464f),
      shadow: Color(0xff000000),
      scrim: Color(0xff000000),
      inverseSurface: Color(0xffe5e1e9),
      inversePrimary: Color(0xff5e5791),
      primaryFixed: Color(0xffe5deff),
      onPrimaryFixed: Color(0xff1a1249),
      primaryFixedDim: Color(0xffc8bfff),
      onPrimaryFixedVariant: Color(0xff463f77),
      secondaryFixed: Color(0xffb2f1c0),
      onSecondaryFixed: Color(0xff00210e),
      secondaryFixedDim: Color(0xff96d5a6),
      onSecondaryFixedVariant: Color(0xff13512d),
      tertiaryFixed: Color(0xffffd8e7),
      onTertiaryFixed: Color(0xff380724),
      tertiaryFixedDim: Color(0xfffeb0d2),
      onTertiaryFixedVariant: Color(0xff6d3350),
      surfaceDim: Color(0xff141318),
      surfaceBright: Color(0xff3a383e),
      surfaceContainerLowest: Color(0xff0e0e13),
      surfaceContainerLow: Color(0xff1c1b20),
      surfaceContainer: Color(0xff201f25),
      surfaceContainerHigh: Color(0xff2a292f),
      surfaceContainerHighest: Color(0xff35343a),
    );
  }

  /// The colours of the e-ink theme: [lightScheme] with pure white surfaces,
  /// and pure black text and accents, for the highest contrast.
  static ColorScheme einkScheme() {
    return lightScheme().copyWith(
      primary: Colors.black,
      onPrimary: Colors.white,
      secondary: Colors.black,
      onSecondary: Colors.white,
      surface: Colors.white,
      onSurface: Colors.black,
      surfaceDim: Colors.white,
      surfaceBright: Colors.white,
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: Colors.white,
      surfaceContainer: Colors.white,
      surfaceContainerHigh: Colors.white,
      surfaceContainerHighest: Colors.white,
    );
  }

  /// A theme with every colour taken from [scheme].
  static ThemeData _fromScheme({
    required ColorScheme scheme,
    required AppColors appColors,
    required AppStyle appStyle,
  }) {
    return ThemeData(
      useMaterial3: false,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      canvasColor: scheme.surfaceContainerHigh,
      cardColor: scheme.surfaceContainerHigh,
      dividerColor: scheme.outlineVariant,
      unselectedWidgetColor: scheme.onSurfaceVariant,
      hintColor: scheme.onSurfaceVariant,
      textTheme: _textTheme,
      appBarTheme: AppBarTheme(
        elevation: 0,
        centerTitle: false,
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateColor.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? scheme.secondary
              : scheme.outline;
        }),
        trackColor: WidgetStateColor.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? scheme.secondary.withValues(alpha: 0.5)
              : scheme.outline.withValues(alpha: 0.5);
        }),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        elevation: 0,
        type: BottomNavigationBarType.fixed,
        selectedLabelStyle: _textTheme.labelSmall,
        unselectedLabelStyle: _textTheme.labelSmall,
        showSelectedLabels: true,
        showUnselectedLabels: true,
        backgroundColor: scheme.surface,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surfaceContainerHigh,
        shape: const RoundedRectangleBorder(),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        shape: const RoundedRectangleBorder(),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: scheme.onSurface),
      ),
      listTileTheme: ListTileThemeData(
        dense: true,
        selectedTileColor: scheme.secondaryContainer,
        selectedColor: scheme.onSecondaryContainer,
        horizontalTitleGap: 0,
      ),
      inputDecorationTheme: InputDecorationTheme(
        enabledBorder: UnderlineInputBorder(
          borderSide: BorderSide(color: scheme.onSurfaceVariant),
        ),
        focusedBorder: UnderlineInputBorder(
          borderSide: BorderSide(color: scheme.primary),
        ),
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbVisibility: WidgetStateProperty.all(true),
      ),
      sliderTheme: SliderThemeData(
        thumbColor: scheme.secondary,
        activeTrackColor: scheme.secondary,
        inactiveTrackColor: scheme.outline.withValues(alpha: 0.5),
        trackShape: const RectangularSliderTrackShape(),
        trackHeight: 2,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
      ),
      extensions: [appColors, appStyle],
    );
  }

  /// The light theme.
  static ThemeData light() {
    ThemeData theme = _fromScheme(
      scheme: lightScheme(),
      appColors: AppColors.light(lightScheme()),
      appStyle: AppStyle.standard,
    );

    return theme.copyWith(
      scrollbarTheme: theme.scrollbarTheme.copyWith(
        thickness: WidgetStateProperty.all(3),
      ),
    );
  }

  /// The dark theme.
  static ThemeData dark() => _fromScheme(
    scheme: darkScheme(),
    appColors: AppColors.dark(darkScheme()),
    appStyle: AppStyle.standard,
  );

  /// The e-ink theme: the colours of [einkScheme], and borders around windows
  /// and text buttons, which would otherwise be white on white.
  static ThemeData eink() {
    ColorScheme scheme = einkScheme();
    ThemeData theme = _fromScheme(
      scheme: scheme,
      appColors: AppColors.eink(scheme),
      appStyle: AppStyle.eink,
    );
    BorderSide border = AppStyle.eink.border;
    RoundedRectangleBorder windowShape = RoundedRectangleBorder(side: border);

    return theme.copyWith(
      textTheme: theme.textTheme.apply(
        bodyColor: scheme.onSurface,
        displayColor: scheme.onSurface,
      ),
      iconTheme: IconThemeData(color: scheme.onSurface),
      scrollbarTheme: theme.scrollbarTheme.copyWith(
        thickness: WidgetStateProperty.all(3),
      ),
      dialogTheme: theme.dialogTheme.copyWith(shape: windowShape),
      popupMenuTheme: theme.popupMenuTheme.copyWith(shape: windowShape),
      bottomSheetTheme: theme.bottomSheetTheme.copyWith(shape: windowShape),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.onSurface,
          side: border,
          shape: const RoundedRectangleBorder(),
        ),
      ),
    );
  }

  /// The theme `MaterialApp` shows for a light brightness when [mode] is
  /// selected.
  static ThemeData lightFor(AppThemeMode mode) =>
      mode == AppThemeMode.eink ? eink() : light();
}
