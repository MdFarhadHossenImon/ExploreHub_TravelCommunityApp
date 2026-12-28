import 'package:flutter/material.dart';
import '../core/i18n.dart';
import '../core/theme.dart';

/// Two-option toggle: Dark | Light. Dark is the default; the choice is saved on this device.
class ThemeSwitch extends StatelessWidget {
  const ThemeSwitch({super.key});

  @override
  Widget build(BuildContext context) {
    Widget opt(String mode, IconData icon, String label) {
      final on = appTheme.value == mode;
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => setThemeMode(mode),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 9),
              decoration: BoxDecoration(color: on ? C.primary : Colors.transparent, borderRadius: BorderRadius.circular(12)),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(icon, size: 17, color: on ? C.on : C.iconSoft),
                const SizedBox(width: 7),
                Text(tr(label), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: on ? C.on : C.muted)),
              ]),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: C.tint, borderRadius: BorderRadius.circular(15)),
      child: Row(children: [opt('dark', Icons.dark_mode_rounded, 'Dark'), opt('light', Icons.light_mode_rounded, 'Light')]),
    );
  }
}
