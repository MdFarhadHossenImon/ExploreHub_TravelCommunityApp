import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 'dark' (default) or 'light'. Remembered on this device; changing it repaints the whole app.
final appTheme = ValueNotifier<String>('dark');
bool get isLight => appTheme.value == 'light';

Future<void> loadThemeMode() async {
  try {
    final p = await SharedPreferences.getInstance();
    appTheme.value = p.getString('theme') == 'light' ? 'light' : 'dark';
  } catch (_) {}
}

Future<void> setThemeMode(String v) async {
  appTheme.value = v == 'light' ? 'light' : 'dark';
  try {
    final p = await SharedPreferences.getInstance();
    await p.setString('theme', appTheme.value);
  } catch (_) {}
}

/// Brand tokens. Dark: deep green surfaces with warm tan accents. Light: white surfaces with a
/// deeper bronze accent, so text and icons in the accent colour stay readable on white.
class C {
  static Color _c(int dark, int light) => Color(isLight ? light : dark);

  static Color get primary => _c(0xFFE8B16D, 0xFF9A5B17); // accent
  static Color get on => _c(0xFF1B2B2A, 0xFFFFFFFF); // text/icons placed on the accent
  static Color get sky => _c(0xFF8FB3AC, 0xFF3F736B); // sage
  static Color get ink => _c(0xFFF1ECE2, 0xFF1B2B2A); // main text
  static Color get muted => _c(0xFF8EA6A2, 0xFF5B706D);
  static Color get line => _c(0xFF2E4B49, 0xFFDFE5E2);
  static Color get bg => _c(0xFF1B3130, 0xFFF6F8F7);
  static Color get card => _c(0xFF223D3C, 0xFFFFFFFF);
  static Color get bar => _c(0xF2152827, 0xF7FFFFFF); // floating bottom bar
  static Color get tint => _c(0x24E8B16D, 0x1F9A5B17);
  static Color get star => _c(0xFFF5B301, 0xFFC78500);
  static Color get ok => _c(0xFFE8B16D, 0xFF9A5B17);
  static Color get danger => _c(0xFFE5806F, 0xFFC0432F);

  /// The only two icon colours in the app: [icon] for actions, features and "on" states, [iconSoft] for
  /// everything else (white in dark mode). Light mode uses lighter shades than the text colours, kept above 3:1 on white.
  /// Icons on photos stay white or [glow]; icons on an accent button use [on].
  static Color get icon => _c(0xFFE8B16D, 0xFFBE7A28);
  static Color get iconSoft => _c(0xFFFFFFFF, 0xFF748B87);

  // The globe: deep green with tan places in dark mode; pale sage with orange places in light mode.
  static List<Color> get globeBox => [_c(0xFF1F3B3A, 0xFFF1F6F3), _c(0xFF0F1F1F, 0xFFD5E3DD)]; // panel, centre to edge
  static List<Color> get globeSea => [_c(0xFF2F6E73, 0xFFD3E9E8), _c(0xFF16393C, 0xFFB3D5D4), _c(0xFF0C2224, 0xFF8DBBBA)];
  static Color get globeAir => _c(0x38E8B16D, 0x4D5E9A8C); // glow around the globe
  static Color get globeGrid => _c(0x0FFFFFFF, 0x59FFFFFF);
  static Color get globeLand => _c(0xFF3F7A64, 0xFF86B999);
  static Color get globeCoast => _c(0xB3A9D6BC, 0xB33F7A64); // zoomed in
  static Color get globeBorder => _c(0x8C8CC3A5, 0x8C3F7A64); // zoomed out
  static Color get globeRegion => _c(0xFFD4EADD, 0xFF2F6350); // state and district lines
  static Color get globeDivision => _c(0xFFE9D9B8, 0xFF7A4512);
  static Color get globeLight => _c(0x1AFFFFFF, 0x38FFFFFF); // shading, lit side
  static Color get globeShade => _c(0x73000000, 0x471F4A45); // shading, far side
  static Color get globeDot => _c(0xFFE8B16D, 0xFFE07B1A); // places
  static Color get globeDotRing => _c(0x40E8B16D, 0x8CFFFFFF);
  static Color get globeHalo => _c(0xE60B1F21, 0xE6F4FAF6); // outline behind map text
  static Color get globeHaloSoft => _c(0xA60B1F21, 0xCCF4FAF6);
  static Color get globeCountry => _c(0xFFF7EFE2, 0xFF1F3A35);
  static Color get globePlace => _c(0xFFFFC98B, 0xFF7A3D0C);
  static Color get globeCity => _c(0xFFFFFFFF, 0xFF16302C);
  static Color get globeDivName => _c(0xFFEAD9B6, 0xFF6B3E12);
  static Color get globeDistName => _c(0xFFE8F1EC, 0xFF1F3A35);
  static Color get globeStateName => _c(0xFFBCD6C8, 0xFF2F5A4B);
  static Color get globeUpaName => _c(0xFFC9DDD2, 0xFF2F5A4B);
  static Color get globeHint => _c(0x99FFFFFF, 0xFF3D5753);

  /// The tan accent on photos and videos, which stay dark in both modes.
  static const glow = Color(0xFFE8B16D);
  static const onGlow = Color(0xFF1B2B2A);
  static const cream = Color(0xFFF5F0E6); // light splash / logo background
}

/// Cards are separated by a hairline border instead of a drop shadow on dark surfaces.
const softShadow = <BoxShadow>[];

OutlineInputBorder _border(Color c) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: c),
    );

// Built with the light / dark constructors, not copyWith: colours that are not named here then follow
// the brand accent instead of Material's default purple.
ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    brightness: isLight ? Brightness.light : Brightness.dark,
    colorScheme: isLight
        ? ColorScheme.light(
            primary: C.primary,
            onPrimary: C.on,
            secondary: C.sky,
            onSecondary: C.on,
            surface: C.card,
            onSurface: C.ink,
            error: C.danger,
            outline: C.line,
          )
        : ColorScheme.dark(
            primary: C.primary,
            onPrimary: C.on,
            secondary: C.sky,
            onSecondary: C.on,
            surface: C.card,
            onSurface: C.ink,
            error: C.danger,
            outline: C.line,
          ),
    scaffoldBackgroundColor: C.bg,
    canvasColor: C.bg,
    dividerColor: C.line,
  );
  final text = GoogleFonts.plusJakartaSansTextTheme(base.textTheme).apply(bodyColor: C.ink, displayColor: C.ink, fontFamilyFallback: const ['NotoSansBengali']);
  return base.copyWith(
    textTheme: text,
    iconTheme: IconThemeData(color: C.iconSoft),
    listTileTheme: ListTileThemeData(iconColor: C.iconSoft),
    appBarTheme: AppBarTheme(
      backgroundColor: C.bg,
      foregroundColor: C.ink,
      iconTheme: IconThemeData(color: C.iconSoft),
      actionsIconTheme: IconThemeData(color: C.iconSoft),
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      titleTextStyle: GoogleFonts.plusJakartaSans(fontSize: 17, fontWeight: FontWeight.w700, color: C.ink),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: C.card,
      prefixIconColor: C.iconSoft,
      suffixIconColor: C.iconSoft,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      hintStyle: GoogleFonts.plusJakartaSans(fontSize: 13, color: C.muted),
      border: _border(C.line),
      enabledBorder: _border(C.line),
      focusedBorder: _border(C.primary),
      errorBorder: _border(C.danger),
      focusedErrorBorder: _border(C.danger),
    ),
    cardColor: C.card,
    dividerTheme: DividerThemeData(color: C.line, thickness: 1),
    dialogTheme: DialogThemeData(backgroundColor: C.card, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22))),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: C.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    ),
    popupMenuTheme: PopupMenuThemeData(color: C.card, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: C.primary,
      contentTextStyle: GoogleFonts.plusJakartaSans(color: C.on, fontWeight: FontWeight.w600),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        backgroundColor: C.card,
        foregroundColor: C.muted,
        selectedBackgroundColor: C.primary,
        selectedForegroundColor: C.on,
        side: BorderSide(color: C.line),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? C.on : C.muted),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? C.primary : C.line),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(backgroundColor: C.primary, foregroundColor: C.on),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: C.primary, iconColor: C.icon)),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(iconColor: C.icon)),
    navigationBarTheme: NavigationBarThemeData(backgroundColor: C.card, indicatorColor: C.primary),
  );
}
