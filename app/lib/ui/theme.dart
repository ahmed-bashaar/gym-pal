import 'package:material_ui/material_ui.dart';

/// Colour tokens from the Gym Pal design system (tokens.css). Two palettes: [chalk] is light, [rubber] is dark.
@immutable
class Gp extends ThemeExtension<Gp> {
  final Color bg, surface, surface2, line, lineStrong, ink, inkMuted;
  final Color accent, onAccent, accentInk, accentSoft;
  final Color done, doneSoft, rest, restSoft, pr, onPr;
  final Color danger, dangerFill, onDanger, focus, scrim;

  const Gp({
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.line,
    required this.lineStrong,
    required this.ink,
    required this.inkMuted,
    required this.accent,
    required this.onAccent,
    required this.accentInk,
    required this.accentSoft,
    required this.done,
    required this.doneSoft,
    required this.rest,
    required this.restSoft,
    required this.pr,
    required this.onPr,
    required this.danger,
    required this.dangerFill,
    required this.onDanger,
    required this.focus,
    required this.scrim,
  });

  static const chalk = Gp(
    bg: Color(0xFFF3F1EA),
    surface: Color(0xFFFFFDF8),
    surface2: Color(0xFFE7E4DA),
    line: Color(0xFFD6D2C6),
    lineStrong: Color(0xFF807D74),
    ink: Color(0xFF161614),
    inkMuted: Color(0xFF57554E),
    accent: Color(0xFFFFCC1F),
    onAccent: Color(0xFF161614),
    accentInk: Color(0xFF6E5200),
    accentSoft: Color(0xFFFFF0B8),
    done: Color(0xFF1D7442),
    doneSoft: Color(0xFFDCEFE2),
    rest: Color(0xFF1F5CB4),
    restSoft: Color(0xFFE1EAF8),
    pr: Color(0xFF161614),
    onPr: Color(0xFFFFCC1F),
    danger: Color(0xFFB3261E),
    dangerFill: Color(0xFFB3261E),
    onDanger: Color(0xFFFFFFFF),
    focus: Color(0xFF161614),
    scrim: Color(0x800A0A09),
  );

  static const rubber = Gp(
    bg: Color(0xFF121312),
    surface: Color(0xFF1C1D1B),
    surface2: Color(0xFF292A27),
    line: Color(0xFF383935),
    lineStrong: Color(0xFF7A7B74),
    ink: Color(0xFFF1EFE8),
    inkMuted: Color(0xFFAAA89F),
    accent: Color(0xFFFFD23F),
    onAccent: Color(0xFF161614),
    accentInk: Color(0xFFFFD23F),
    accentSoft: Color(0xFF3A3210),
    done: Color(0xFF63D394),
    doneSoft: Color(0xFF15301F),
    rest: Color(0xFF8DB9FF),
    restSoft: Color(0xFF15243A),
    pr: Color(0xFFF1EFE8),
    onPr: Color(0xFF161614),
    danger: Color(0xFFFFB4AB),
    dangerFill: Color(0xFF8C1D18),
    onDanger: Color(0xFFFFDAD6),
    focus: Color(0xFFFFD23F),
    scrim: Color(0x800A0A09),
  );

  // ThemeExtension asks for these two. A palette is used whole, so there is nothing to copy or blend.
  @override
  Gp copyWith() => this;

  @override
  Gp lerp(Gp? other, double t) => t < .5 ? this : (other ?? this);
}

extension GpContext on BuildContext {
  Gp get gp => Theme.of(this).extension<Gp>()!;
}

// Spacing, radii and tap sizes, in dp.
const space1 = 4.0, space2 = 8.0, space3 = 12.0, space4 = 16.0, space6 = 24.0, space8 = 32.0, space12 = 48.0;
const radiusSm = 6.0, radiusMd = 12.0, radiusLg = 20.0;

/// Smallest tap target ([tapMin]), the usual one in the gym ([tapGym]) and the pinned main button ([tapXl]).
const tapMin = 48.0, tapGym = 56.0, tapXl = 64.0;

const _displayFont = 'BarlowCondensed';
const _textFont = 'Barlow';
const _tabularFigures = [FontFeature.tabularFigures()];

/// Type scale. Colours come from the theme (DefaultTextStyle / explicit).
class GpText {
  static const numXl = TextStyle(
    fontFamily: _displayFont,
    fontSize: 72,
    height: 1,
    fontWeight: FontWeight.w800,
    fontFeatures: _tabularFigures,
  );
  static const numLg = TextStyle(
    fontFamily: _displayFont,
    fontSize: 48,
    height: 1,
    fontWeight: FontWeight.w700,
    fontFeatures: _tabularFigures,
  );
  static const numMd = TextStyle(
    fontFamily: _displayFont,
    fontSize: 24,
    height: 28 / 24,
    fontWeight: FontWeight.w700,
    fontFeatures: _tabularFigures,
  );
  static const titleLg = TextStyle(
    fontFamily: _displayFont,
    fontSize: 34,
    height: 36 / 34,
    fontWeight: FontWeight.w800,
    letterSpacing: .34,
  );
  static const title = TextStyle(fontFamily: _displayFont, fontSize: 24, height: 28 / 24, fontWeight: FontWeight.w700);
  static const titleSm = TextStyle(
    fontFamily: _displayFont,
    fontSize: 20,
    height: 24 / 20,
    fontWeight: FontWeight.w700,
  );
  static const overline = TextStyle(
    fontFamily: _displayFont,
    fontSize: 14,
    height: 16 / 14,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.4,
  );
  static const body = TextStyle(fontFamily: _textFont, fontSize: 16, height: 1.5, fontWeight: FontWeight.w400);
  static const bodyStrong = TextStyle(fontFamily: _textFont, fontSize: 16, height: 1.5, fontWeight: FontWeight.w600);
  static const label = TextStyle(fontFamily: _textFont, fontSize: 16, height: 1.25, fontWeight: FontWeight.w700);
  static const caption = TextStyle(fontFamily: _textFont, fontSize: 13, height: 18 / 13, fontWeight: FontWeight.w500);
}

/// The Material theme built from the tokens above, light or dark.
ThemeData gpTheme(Brightness brightness) {
  final colors = brightness == Brightness.light ? Gp.chalk : Gp.rubber;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: colors.accent,
    onPrimary: colors.onAccent,
    secondary: colors.ink,
    onSecondary: colors.bg,
    error: colors.danger,
    onError: colors.onDanger,
    surface: colors.surface,
    onSurface: colors.ink,
  );
  return ThemeData(
    // Phone tap targets (48dp) on web and desktop too.
    visualDensity: VisualDensity.standard,
    iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(minimumSize: const Size.square(tapMin))),
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: colors.bg,
    fontFamily: _textFont,
    extensions: [colors],
    splashFactory: NoSplash.splashFactory,
    textTheme: TextTheme(
      bodyMedium: GpText.body.copyWith(color: colors.ink),
      bodyLarge: GpText.body.copyWith(color: colors.ink),
      labelLarge: GpText.label.copyWith(color: colors.ink),
    ),
    iconTheme: IconThemeData(color: colors.ink, size: 24),
    dividerColor: colors.line,
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: colors.surface,
      modalBackgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(radiusLg))),
      showDragHandle: true,
      dragHandleColor: colors.lineStrong,
    ),
    // Stock dialogs (time picker) would otherwise draw yellow text on white.
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: colors.accentInk, minimumSize: const Size.square(tapMin)),
    ),
    // Text fields: the accent (yellow) is unreadable on light surfaces, so focus uses ink.
    inputDecorationTheme: InputDecorationTheme(
      floatingLabelStyle: TextStyle(color: colors.ink),
      focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: colors.ink, width: 2)),
    ),
    textSelectionTheme: TextSelectionThemeData(cursorColor: colors.ink, selectionHandleColor: colors.ink),
    timePickerTheme: TimePickerThemeData(backgroundColor: colors.surface, dialBackgroundColor: colors.surface2),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: colors.ink,
      contentTextStyle: GpText.body.copyWith(color: colors.bg),
      actionTextColor: colors.bg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusMd)),
    ),
  );
}
