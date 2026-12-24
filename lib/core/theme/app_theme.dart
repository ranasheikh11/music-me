import 'package:material_ui/material_ui.dart';

/// Sky palette — the single source of truth for the app's colours.
abstract final class SkyPalette {
  static const s50 = Color(0xFFF0F9FF);
  static const s100 = Color(0xFFE0F2FE);
  static const s200 = Color(0xFFBAE6FD);
  static const s300 = Color(0xFF7DD3FC);
  static const s400 = Color(0xFF38BDF8);
  static const s500 = Color(0xFF0EA5E9);
  static const s600 = Color(0xFF0284C7);
  static const s700 = Color(0xFF0369A1);
  static const s800 = Color(0xFF075985);
  static const s900 = Color(0xFF0C4A6E);
  static const night = Color(0xFF071526);
  static const nightCard = Color(0xFF0E2238);
}

/// Design tokens that sit on top of [ThemeData]. Swap values here to re-skin.
@immutable
class AppTokens extends ThemeExtension<AppTokens> {
  const AppTokens({
    required this.bgTop,
    required this.bgBottom,
    required this.card,
    required this.cardBorder,
    required this.muted,
    required this.accentGradient,
    required this.shadow,
    required this.blob,
  });

  final Color bgTop;
  final Color bgBottom;
  final Color card;
  final Color cardBorder;
  final Color muted;
  final Gradient accentGradient;
  final Color shadow;
  final Color blob;

  static const radiusS = 12.0;
  static const radiusM = 18.0;
  static const radiusL = 26.0;

  static const light = AppTokens(
    bgTop: Color(0xFFE6F3FC),
    bgBottom: Color(0xFFF6FAFD),
    card: Color(0xE6FFFFFF),
    cardBorder: Color(0xFFDCEBF6),
    muted: Color(0xFF52708A),
    accentGradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [SkyPalette.s400, SkyPalette.s600],
    ),
    shadow: Color(0x330284C7),
    blob: SkyPalette.s300,
  );

  static const dark = AppTokens(
    bgTop: Color(0xFF0B2A47),
    bgBottom: SkyPalette.night,
    card: Color(0xB30E2238),
    cardBorder: Color(0x17FFFFFF),
    muted: Color(0xFF8DB4D2),
    accentGradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [SkyPalette.s500, SkyPalette.s800],
    ),
    shadow: Color(0x66000000),
    blob: SkyPalette.s700,
  );

  @override
  AppTokens copyWith({Color? bgTop, Color? bgBottom, Color? card, Color? cardBorder, Color? muted, Gradient? accentGradient, Color? shadow, Color? blob}) =>
      AppTokens(
        bgTop: bgTop ?? this.bgTop,
        bgBottom: bgBottom ?? this.bgBottom,
        card: card ?? this.card,
        cardBorder: cardBorder ?? this.cardBorder,
        muted: muted ?? this.muted,
        accentGradient: accentGradient ?? this.accentGradient,
        shadow: shadow ?? this.shadow,
        blob: blob ?? this.blob,
      );

  @override
  AppTokens lerp(ThemeExtension<AppTokens>? other, double t) {
    if (other is! AppTokens) return this;
    return AppTokens(
      bgTop: Color.lerp(bgTop, other.bgTop, t)!,
      bgBottom: Color.lerp(bgBottom, other.bgBottom, t)!,
      card: Color.lerp(card, other.card, t)!,
      cardBorder: Color.lerp(cardBorder, other.cardBorder, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      accentGradient: t < 0.5 ? accentGradient : other.accentGradient,
      shadow: Color.lerp(shadow, other.shadow, t)!,
      blob: Color.lerp(blob, other.blob, t)!,
    );
  }
}

extension TokensX on BuildContext {
  AppTokens get tokens => Theme.of(this).extension<AppTokens>()!;
}

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final tokens = dark ? AppTokens.dark : AppTokens.light;
  final scheme = ColorScheme.fromSeed(seedColor: SkyPalette.s500, brightness: brightness).copyWith(
    primary: dark ? SkyPalette.s400 : SkyPalette.s600,
    onPrimary: dark ? SkyPalette.night : Colors.white,
    primaryContainer: dark ? SkyPalette.s800 : SkyPalette.s100,
    onPrimaryContainer: dark ? SkyPalette.s100 : SkyPalette.s900,
    secondary: dark ? SkyPalette.s300 : SkyPalette.s700,
    surface: dark ? SkyPalette.nightCard : Colors.white,
    onSurface: dark ? const Color(0xFFE6F3FC) : const Color(0xFF0B2540),
    onSurfaceVariant: tokens.muted,
    outlineVariant: dark ? const Color(0x2238BDF8) : SkyPalette.s200,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.transparent,
    extensions: [tokens],
    visualDensity: VisualDensity.adaptivePlatformDensity,
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: const AppBarTheme(backgroundColor: Colors.transparent, elevation: 0, scrolledUnderElevation: 0),
    cardTheme: CardThemeData(
      color: tokens.card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.radiusM),
        side: BorderSide(color: tokens.cardBorder),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.transparent,
      indicatorColor: scheme.primaryContainer,
      labelTextStyle: WidgetStatePropertyAll(TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: scheme.onSurface)),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: Colors.transparent,
      indicatorColor: scheme.primaryContainer,
    ),
    sliderTheme: SliderThemeData(
      trackHeight: 4,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7, elevation: 0),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
      activeTrackColor: scheme.primary,
      inactiveTrackColor: scheme.primary.withValues(alpha: 0.2),
      thumbColor: scheme.primary,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: tokens.card,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(40), borderSide: BorderSide(color: tokens.cardBorder)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(40), borderSide: BorderSide(color: scheme.outlineVariant)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(40), borderSide: BorderSide(color: scheme.primary, width: 1.6)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      backgroundColor: dark ? SkyPalette.s800 : SkyPalette.s900,
      contentTextStyle: const TextStyle(color: Colors.white),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: dark ? SkyPalette.nightCard : Colors.white,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppTokens.radiusL))),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5, letterSpacing: -0.1),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5, letterSpacing: -0.1),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(shape: const StadiumBorder(), textStyle: const TextStyle(fontWeight: FontWeight.w700)),
    ),
    chipTheme: ChipThemeData(
      shape: const StadiumBorder(),
      side: BorderSide(color: tokens.cardBorder),
      backgroundColor: tokens.card,
      labelStyle: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: scheme.onSurface),
      iconTheme: IconThemeData(color: scheme.primary, size: 18),
      selectedColor: scheme.primaryContainer,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: dark ? SkyPalette.nightCard : Colors.white,
      elevation: 8,
      shadowColor: Colors.black38,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: tokens.cardBorder)),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: dark ? SkyPalette.s800 : SkyPalette.s900, borderRadius: BorderRadius.circular(8)),
      textStyle: const TextStyle(color: Colors.white, fontSize: 12),
      waitDuration: const Duration(milliseconds: 450),
    ),
    scrollbarTheme: ScrollbarThemeData(
      thickness: const WidgetStatePropertyAll(5),
      radius: const Radius.circular(8),
      thumbColor: WidgetStatePropertyAll(scheme.onSurface.withValues(alpha: 0.18)),
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1),
    textTheme: Typography.material2021().black.apply(
          bodyColor: scheme.onSurface,
          displayColor: scheme.onSurface,
        ),
  );
}
