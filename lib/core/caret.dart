import 'package:flutter/services.dart';

/// Keeps the cursor on the line being edited in multi-line text fields.
///
/// When text wraps, the end of one line and the start of the next are the same position in the text.
/// Browsers and keyboards report only the position, so Flutter draws the cursor on the lower line,
/// although the next letter is added to the upper one. After typing or deleting up to a space,
/// this tells Flutter to use the upper line, as other apps do.
class CaretLineFormatter extends TextInputFormatter {
  const CaretLineFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final sel = newValue.selection;
    // Leave a word the keyboard is still composing alone (Bangla and predictive keyboards).
    if (!sel.isValid || !sel.isCollapsed || (newValue.composing.isValid && !newValue.composing.isCollapsed)) return newValue;
    final at = sel.baseOffset;
    if (at == 0 || at >= newValue.text.length) return newValue;
    final before = newValue.text[at - 1];
    if (before != ' ' && before != '\t') return newValue;
    return newValue.copyWith(selection: TextSelection.collapsed(offset: at, affinity: TextAffinity.upstream));
  }
}

/// `inputFormatters` for every text field with more than one line.
const multiline = <TextInputFormatter>[CaretLineFormatter()];
