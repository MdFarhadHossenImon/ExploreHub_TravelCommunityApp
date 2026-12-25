import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;
import 'package:explorehub/screens/auth.dart';

void main() {
  Future<List<bool>> open(WidgetTester t, Future<void> Function(String) save) async {
    final results = <bool>[];
    await t.pumpWidget(MaterialApp(
      home: Builder(
        builder: (c) => TextButton(onPressed: () async => results.add(await askNewPassword(c, save)), child: const Text('open')),
      ),
    ));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    return results;
  }

  testWidgets('a short password keeps the dialog open and is not saved', (t) async {
    final saved = <String>[];
    final results = await open(t, (p) async => saved.add(p));
    await t.enterText(find.byType(TextField), 'short');
    await t.tap(find.text('Save password'));
    await t.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(saved, isEmpty);

    await t.enterText(find.byType(TextField), 'long enough');
    await t.tap(find.text('Save password'));
    await t.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(saved, ['long enough']);
    expect(results, [true]);
  });

  testWidgets('a refused password shows the reason and can be retried', (t) async {
    var calls = 0;
    final results = await open(t, (_) async {
      if (++calls == 1) throw const AuthException('New password should be different');
    });
    await t.enterText(find.byType(TextField), 'same as before');
    await t.tap(find.text('Save password'));
    await t.pumpAndSettle();
    expect(find.text('New password should be different'), findsOneWidget);
    await t.tap(find.text('Save password'));
    await t.pumpAndSettle();
    expect(results, [true]);
  });

  testWidgets('cancel returns false', (t) async {
    final results = await open(t, (_) async {});
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(results, [false]);
  });
}
