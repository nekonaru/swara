import 'package:flutter/material.dart';
import '../utils/motion.dart';

/// The app's single typeface. Declared in pubspec.yaml under the same family
/// name, bundled so it renders offline like everything else in Swara.
const String kSwaraFontFamily = 'PlusJakartaSans';

/// Swara's own page transition: a short fade with a small upward drift and a
/// whisper of scale, so a pushed page feels like it settles into place
/// instead of snapping or zooming. Reduced motion skips all of it.
class _SwaraPageTransitions extends PageTransitionsBuilder {
  const _SwaraPageTransitions();

  @override
  Widget buildTransitions<T>(
    PageRoute<T>? route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (reduceMotion(context)) return child;
    final curved = CurvedAnimation(
      parent: animation,
      curve: SwaraMotion.emphasized,
      reverseCurve: SwaraMotion.exit,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.035),
          end: Offset.zero,
        ).animate(curved),
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.985, end: 1).animate(curved),
          child: child,
        ),
      ),
    );
  }
}

/// Spacing tokens. Screens use these instead of repeating raw numbers, so
/// density stays consistent across the app.
abstract final class SwaraSpace {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;
}

/// Corner tokens. One family of rounded shapes: chips and artwork sit at
/// [tile], cards and sheets at [card] and [sheet], and anything that should
/// read as a capsule uses [pill].
abstract final class SwaraRadius {
  static const double chip = 12;
  static const double tile = 14;
  static const double card = 20;
  static const double hero = 24;
  static const double sheet = 28;
  static const double pill = 999;
}

/// The single source of truth for every visual default in Swara.
///
/// Screens used to style their own app bars, cards, dialogs, buttons and
/// muted text, so each one drifted a little on its own: one app bar was
/// elevated, the next flat, a card had a 12 px corner here and a 20 px one
/// there, and subtitles came in three different greys. Anything a screen does
/// not style by hand now comes from here, so a plain widget already matches
/// the rest of the app.
///
/// Motion lives here too: one page transition for every screen (the player
/// keeps its own slide up route in utils/page_transitions.dart).
///
/// Theme construction reads the seed, brightness and AMOLED flag only, so the
/// result is memoized: MusicApp rebuilds this on every consumer frame and
/// rebuilding two ThemeData objects each time was wasted work.
final Map<String, ThemeData> _swaraThemeCache = <String, ThemeData>{};

ThemeData buildSwaraTheme({
  required Color seed,
  required Brightness brightness,
  bool amoledBlack = false,
  ColorScheme? dynamicScheme,
}) {
  // When a dynamic scheme is in play the key must reflect the scheme
  // itself: two schemes from palette switches would otherwise collide and
  // keep the app stuck on the stale palette until cache expiry.
  final schemeKey = dynamicScheme != null
      ? 'dyn-${dynamicScheme.primary.toARGB32()}-'
          '${dynamicScheme.secondary.toARGB32()}-'
          '${dynamicScheme.tertiary.toARGB32()}-'
          '${dynamicScheme.surface.toARGB32()}'
      : '${seed.toARGB32()}';
  final key = '$schemeKey|$brightness|$amoledBlack';
  final cached = _swaraThemeCache[key];
  if (cached != null) return cached;
  final theme = _buildSwaraTheme(
    seed: seed,
    brightness: brightness,
    amoledBlack: amoledBlack,
    dynamicScheme: dynamicScheme,
  );
  // A user with a dozen accent colors could shuffle through several themes;
  // keep the cache tiny, there are only a handful of distinct combinations.
  if (_swaraThemeCache.length >= 8) _swaraThemeCache.clear();
  _swaraThemeCache[key] = theme;
  return theme;
}

ThemeData _buildSwaraTheme({
  required Color seed,
  required Brightness brightness,
  bool amoledBlack = false,
  ColorScheme? dynamicScheme,
}) {
  final bool isDark = brightness == Brightness.dark;
  // The AMOLED option promises a pitch black background, so the surface
  // itself goes black while every other container keeps its seeded tone and
  // stays visible on top of it.
  final bool black = isDark && amoledBlack;

  final ColorScheme scheme = (dynamicScheme ??
          ColorScheme.fromSeed(
            seedColor: seed,
            brightness: brightness,
          ))
      .copyWith(
    // copyWith ignores nulls, so this only replaces the surface when the
    // AMOLED option is on and keeps the seeded/dynamic value otherwise.
    surface: black ? Colors.black : null,
  );
  final Color background = black ? Colors.black : scheme.surface;

  final base = ThemeData(
    useMaterial3: true,
    fontFamily: kSwaraFontFamily,
    colorScheme: scheme,
    // Let ThemeData build the Material 3 text theme from the active color
    // scheme. A hand-built Typography once inverted black and white, which
    // painted dark theme text in near-black on a dark surface.
    scaffoldBackgroundColor: background,
    // Read directly by a few Material widgets, so these follow the black
    // surface as well instead of leaving a grey edge in an AMOLED theme.
    canvasColor: black ? Colors.black : scheme.surface,
    cardColor: black ? Colors.black : scheme.surface,

    // Flat, same colour while the content scrolls under it. Screens no
    // longer need to fight the default elevation shift with their own
    // backgroundColor overrides.
    appBarTheme: AppBarThemeData(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: kSwaraFontFamily,
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: scheme.onSurface,
      ),
    ),

    // Cards read as cards on every theme: no shadow, a lifted container
    // tone from the scheme, one generous corner radius everywhere.
    cardTheme: CardThemeData(
      elevation: 0,
      color: scheme.surfaceContainerHigh,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(SwaraRadius.card),
      ),
    ),

    dialogTheme: DialogThemeData(
      elevation: 0,
      backgroundColor: scheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(SwaraRadius.sheet),
      ),
      titleTextStyle: TextStyle(
        fontFamily: kSwaraFontFamily,
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: scheme.onSurface,
      ),
      contentTextStyle: TextStyle(
        fontFamily: kSwaraFontFamily,
        fontSize: 14,
        height: 1.45,
        color: scheme.onSurfaceVariant,
      ),
    ),

    // One shape for every list row, so the press ripple is rounded the same
    // way in Settings, the song menus and the folder lists.
    listTileTheme: ListTileThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(SwaraRadius.tile),
      ),
      iconColor: scheme.onSurfaceVariant,
      textColor: scheme.onSurface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
    ),

    // Stadium buttons with a semibold label: the same tap target and the
    // same weight everywhere instead of per screen tweaks.
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        textStyle: const TextStyle(
            fontFamily: kSwaraFontFamily, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        textStyle: const TextStyle(
            fontFamily: kSwaraFontFamily, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: const StadiumBorder(),
        textStyle: const TextStyle(
            fontFamily: kSwaraFontFamily, fontWeight: FontWeight.w600),
      ),
    ),

    // The bottom shell: a quiet tonal bar with a capsule indicator, labels
    // always visible so the three destinations never shift position.
    navigationBarTheme: NavigationBarThemeData(
      height: 72,
      elevation: 0,
      backgroundColor: scheme.surfaceContainer,
      indicatorColor: scheme.primaryContainer,
      indicatorShape: const StadiumBorder(),
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontFamily: kSwaraFontFamily,
          fontSize: 12,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          size: 24,
          color: selected ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
        );
      }),
    ),

    // Tonal chips that read as pills, with the selected state filled.
    chipTheme: ChipThemeData(
      backgroundColor: scheme.surfaceContainerHigh,
      selectedColor: scheme.secondaryContainer,
      disabledColor: scheme.surfaceContainerLow,
      labelStyle: TextStyle(
        fontFamily: kSwaraFontFamily,
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: scheme.onSurface,
      ),
      secondaryLabelStyle: TextStyle(
        fontFamily: kSwaraFontFamily,
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: scheme.onSecondaryContainer,
      ),
      side: BorderSide.none,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(SwaraRadius.pill),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    ),

    // A slim slider with a thumb that grows on drag, used by the player
    // seek bar and every settings slider.
    sliderTheme: SliderThemeData(
      trackHeight: 4,
      activeTrackColor: scheme.primary,
      inactiveTrackColor: scheme.surfaceContainerHighest,
      thumbColor: scheme.primary,
      overlayColor: scheme.primary.withValues(alpha: 0.12),
      trackShape: const RoundedRectSliderTrackShape(),
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
    ),

    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        shape: WidgetStateProperty.all(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(SwaraRadius.pill),
          ),
        ),
        side: WidgetStateProperty.all(
          BorderSide(color: scheme.outlineVariant),
        ),
        textStyle: WidgetStateProperty.all(
          const TextStyle(
              fontFamily: kSwaraFontFamily,
              fontSize: 13,
              fontWeight: FontWeight.w600),
        ),
      ),
    ),

    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected)
              ? scheme.onPrimary
              : scheme.outline),
      trackColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected)
              ? scheme.primary
              : scheme.surfaceContainerHighest),
      trackOutlineColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected)
              ? Colors.transparent
              : scheme.outline),
    ),

    // Fields share one soft filled shape instead of the default underline.
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerHigh,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(SwaraRadius.tile),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(SwaraRadius.tile),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(SwaraRadius.tile),
        borderSide: BorderSide(color: scheme.primary, width: 1.5),
      ),
    ),

    badgeTheme: BadgeThemeData(
      backgroundColor: scheme.secondaryContainer,
      textColor: scheme.onSecondaryContainer,
      textStyle: const TextStyle(
          fontFamily: kSwaraFontFamily,
          fontSize: 10,
          fontWeight: FontWeight.w700),
    ),

    // Floating by default, so snackbars no longer hug the screen edge when a
    // screen forgets to ask for floating itself.
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      // A visible close button lets users dismiss feedback immediately
      // instead of waiting for the timeout.
      showCloseIcon: true,
      elevation: 0,
      backgroundColor: scheme.inverseSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(SwaraRadius.tile),
      ),
      contentTextStyle: TextStyle(
        fontFamily: kSwaraFontFamily,
        fontSize: 14,
        color: scheme.onInverseSurface,
      ),
    ),

    dividerTheme: DividerThemeData(
      color: scheme.outlineVariant,
      space: 1,
      thickness: 1,
    ),

    // Library tabs as capsule chips: the selected tab is a filled pill
    // instead of a hairline under the label, which made the top of the home
    // screen look busier than the rest of the app.
    tabBarTheme: TabBarThemeData(
      labelColor: scheme.onSecondaryContainer,
      unselectedLabelColor: scheme.onSurfaceVariant,
      labelStyle: const TextStyle(fontSize: 14, fontFamily: kSwaraFontFamily, fontWeight: FontWeight.w700),
      unselectedLabelStyle: const TextStyle(
          fontSize: 14,
          fontFamily: kSwaraFontFamily,
          fontWeight: FontWeight.w500),
      indicatorSize: TabBarIndicatorSize.tab,
      indicator: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(SwaraRadius.pill),
      ),
      indicatorColor: scheme.secondaryContainer,
      dividerColor: Colors.transparent,
      overlayColor: WidgetStateProperty.all(
        scheme.onSurface.withValues(alpha: 0.06),
      ),
      splashBorderRadius: BorderRadius.circular(SwaraRadius.pill),
    ),

    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(SwaraRadius.sheet)),
      ),
      dragHandleColor: scheme.onSurfaceVariant.withValues(alpha: 0.4),
    ),

    progressIndicatorTheme: ProgressIndicatorThemeData(
      // Track colour from the scheme, so a loading bar no longer shows the
      // default purple track when the accent is teal or orange.
      linearTrackColor: scheme.surfaceContainerHighest,
      circularTrackColor: scheme.surfaceContainerHighest,
    ),

    // One transition for the whole app, quick on the way back.
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: <TargetPlatform, PageTransitionsBuilder>{
        TargetPlatform.android: _SwaraPageTransitions(),
        TargetPlatform.linux: _SwaraPageTransitions(),
        TargetPlatform.windows: _SwaraPageTransitions(),
      },
    ),
  );

  // Type scale: the default Material 3 sizes keep their metrics, but headings
  // get tighter tracking and heavier weight so the hierarchy reads at a
  // glance, and body copy gets a little more air between lines.
  final TextTheme text = base.textTheme.copyWith(
    displaySmall: base.textTheme.displaySmall
        ?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.5),
    headlineMedium: base.textTheme.headlineMedium
        ?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.4),
    headlineSmall: base.textTheme.headlineSmall
        ?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.3),
    titleLarge: base.textTheme.titleLarge
        ?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.2),
    titleMedium:
        base.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
    titleSmall:
        base.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
    bodyLarge: base.textTheme.bodyLarge?.copyWith(height: 1.5),
    bodyMedium: base.textTheme.bodyMedium?.copyWith(height: 1.45),
    labelLarge:
        base.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
  );

  return base.copyWith(textTheme: text);
}
