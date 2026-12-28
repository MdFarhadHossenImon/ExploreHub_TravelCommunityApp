import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:explorehub/data/mock_data.dart';
import 'package:explorehub/data/place_requests.dart';
import 'package:explorehub/screens/place_picker.dart';

Map<String, dynamic> _osm(String name, String country, double lat, double lng) =>
    {'name': name, 'display_name': '$name, Somewhere, $country', 'lat': '$lat', 'lon': '$lng', 'address': {'country': country}};

void main() {
  test('names come before areas and countries', () {
    final p = places.first;
    expect(matchPlaces(places, p.name.substring(0, 4).toUpperCase()).first.name.toLowerCase(), startsWith(p.name.substring(0, 4).toLowerCase()));
    expect(matchPlaces(places, '${p.country}, ${p.name}'), contains(p));
    expect(matchPlaces(places, 'zzzz nowhere'), isEmpty);
  });

  test('a map result that Explore lists becomes the listed place', () {
    final p = places.firstWhere((p) => p.lat != null);
    final r = parseMapResults([
      _osm(p.name, p.country, p.lat!, p.lng!),
      _osm(p.name, 'Elsewhere', p.lat! > 0 ? p.lat! - 40 : p.lat! + 40, p.lng!),
      _osm('Bichanakandi', 'Bangladesh', 25.17, 91.88),
      {'name': 'No position', 'address': {'country': 'Bangladesh'}},
    ], places);
    expect(r.map((x) => x.placeId), [p.id, null, null]);
    expect(r.last.name, 'Bichanakandi');
  });

  testWidgets('search the map and pick a new place', (t) async {
    TagPlace? got;
    var searches = 0;
    await t.pumpWidget(MaterialApp(
      home: Builder(
        builder: (c) => TextButton(
          onPressed: () async => got = await Navigator.push<TagPlace>(c, MaterialPageRoute(builder: (_) => PlacePickerScreen(search: (q) async {
                searches++;
                if (searches == 1) throw Exception('down');
                return parseMapResults([_osm('Bichanakandi', 'Bangladesh', 25.17, 91.88)], places);
              }))),
          child: const Text('open'),
        ),
      ),
    ));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'bichana');
    await t.pump();
    expect(searches, 0); // typing alone never calls the map service
    await t.tap(find.textContaining('Search on the map'));
    await t.pumpAndSettle();
    await t.tap(find.textContaining('Tap to try again'));
    await t.pumpAndSettle();
    await t.tap(find.text('Bichanakandi'));
    await t.pumpAndSettle();
    expect((got!.isNew, got!.country, got!.lat), (true, 'Bangladesh', 25.17));
  });
}
