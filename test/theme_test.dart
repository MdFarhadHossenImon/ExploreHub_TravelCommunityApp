import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:explorehub/core/theme.dart';
import 'package:explorehub/widgets/theme_switch.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return ((x > y ? x : y) + .05) / ((x > y ? y : x) + .05);
}

void main() {
  tearDown(() => appTheme.value = 'dark');

  test('dark is the default and the choice is remembered', () async {
    SharedPreferences.setMockInitialValues({});
    await loadThemeMode();
    expect(isLight, false);
    await setThemeMode('light');
    appTheme.value = 'dark';
    await loadThemeMode();
    expect(isLight, true);
  });

  test('text is readable in both modes', () {
    for (final mode in ['dark', 'light']) {
      appTheme.value = mode;
      for (final surface in [C.bg, C.card]) {
        expect(_contrast(C.ink, surface), greaterThan(7), reason: mode);
        expect(_contrast(C.muted, surface), greaterThan(4.2), reason: mode);
        expect(_contrast(C.primary, surface), greaterThan(4.5), reason: mode);
      }
      expect(_contrast(C.on, C.primary), greaterThan(4.5), reason: mode);
    }
  });

  test('both icon colours are visible in both modes, and light mode is lighter than its text', () {
    for (final mode in ['dark', 'light']) {
      appTheme.value = mode;
      for (final surface in [C.bg, C.card]) {
        expect(_contrast(C.icon, surface), greaterThan(3), reason: mode);
        expect(_contrast(C.iconSoft, surface), greaterThan(3), reason: mode);
      }
    }
    expect(C.icon.computeLuminance(), greaterThan(C.primary.computeLuminance()));
    expect(C.iconSoft.computeLuminance(), greaterThan(C.muted.computeLuminance()));
  });

  test('globe names and the hint are readable in both modes', () {
    for (final mode in ['dark', 'light']) {
      appTheme.value = mode;
      for (final surface in [C.globeLand, C.globeSea[1]]) {
        expect(_contrast(C.globeCountry, surface), greaterThan(4.2), reason: mode);
        expect(_contrast(C.globeCity, surface), greaterThan(4.2), reason: mode);
        expect(_contrast(C.globePlace, surface), greaterThan(3), reason: mode);
      }
      for (final box in C.globeBox) {
        expect(_contrast(Color.alphaBlend(C.globeHint, box), box), greaterThan(4.2), reason: mode);
      }
    }
  });

  test('icons without their own colour follow the theme', () {
    for (final mode in ['dark', 'light']) {
      appTheme.value = mode;
      final t = buildTheme();
      expect([t.iconTheme.color, t.appBarTheme.iconTheme?.color, t.listTileTheme.iconColor], everyElement(C.iconSoft), reason: mode);
    }
  });

  test('no default Material purple leaks into the theme', () {
    for (final mode in ['dark', 'light']) {
      appTheme.value = mode;
      const material = ColorScheme.dark(), materialLight = ColorScheme.light();
      final c = buildTheme().colorScheme;
      expect(c.primary, C.primary);
      expect([material.primary, materialLight.primary], isNot(contains(c.primaryContainer)), reason: mode);
    }
  });

  testWidgets('tapping Light switches the mode', (t) async {
    SharedPreferences.setMockInitialValues({});
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: ThemeSwitch())));
    await t.tap(find.text('Light'));
    expect(appTheme.value, 'light');
  });
}
