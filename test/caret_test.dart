// Cursor position where a long line wraps in a multi-line field.
import 'package:explorehub/core/caret.dart';
import 'package:explorehub/screens/feedback.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Deletes "x" just before a word that sits on the next line; returns the cursor's top.
  Future<double> caretTop(WidgetTester t, {required bool fixed}) async {
    final ctl = TextEditingController();
    await t.pumpWidget(MaterialApp(
      home: Scaffold(body: SizedBox(width: 200, child: TextField(controller: ctl, maxLines: 5, inputFormatters: fixed ? multiline : null))),
    ));
    await t.showKeyboard(find.byType(TextField));
    t.testTextInput.updateEditingValue(const TextEditingValue(text: 'aaaa x bbbbbbbbbbbb', selection: TextSelection.collapsed(offset: 6)));
    await t.pump();
    t.testTextInput.updateEditingValue(const TextEditingValue(text: 'aaaa  bbbbbbbbbbbb', selection: TextSelection.collapsed(offset: 5)));
    t.testTextInput.updateEditingValue(const TextEditingValue(text: 'aaaa bbbbbbbbbbbb', selection: TextSelection.collapsed(offset: 5)));
    await t.pump();
    final e = t.state<EditableTextState>(find.byType(EditableText)).renderEditable;
    expect(e.getLocalRectForCaret(const TextPosition(offset: 8)).top, greaterThan(10), reason: 'the long word is on line 2');
    return e.getLocalRectForCaret(ctl.selection.extent).top;
  }

  testWidgets('the cursor stays on the upper line after deleting up to a wrap', (t) async {
    expect(await caretTop(t, fixed: false), greaterThan(10)); // Flutter's own behaviour: drops to line 2
    await t.pumpWidget(const SizedBox());
    expect(await caretTop(t, fixed: true), lessThan(10));
  });

  test('composing text, selections and line ends are left alone', () {
    const f = CaretLineFormatter();
    for (final v in const [
      TextEditingValue(text: 'a b', selection: TextSelection.collapsed(offset: 2), composing: TextRange(start: 0, end: 2)),
      TextEditingValue(text: 'a b', selection: TextSelection(baseOffset: 0, extentOffset: 2)),
      TextEditingValue(text: 'a ', selection: TextSelection.collapsed(offset: 2)),
      TextEditingValue(text: 'a\nb', selection: TextSelection.collapsed(offset: 2)),
    ]) {
      expect(f.formatEditUpdate(TextEditingValue.empty, v), v);
    }
  });

  test('feedback photos are recognised by content, not name', () {
    expect(photoType(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0]))?.$2, 'image/jpeg');
    expect(photoType(Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0]))?.$2, 'image/png');
    expect(photoType(Uint8List.fromList('RIFF0000WEBP'.codeUnits))?.$2, 'image/webp');
    expect(photoType(Uint8List.fromList('0000ftypheic'.codeUnits)), isNull);
    expect(photoType(Uint8List(0)), isNull);
  });
}
