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

  /// The tan accent on photos, videos and the globe, which stay dark in both modes.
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
