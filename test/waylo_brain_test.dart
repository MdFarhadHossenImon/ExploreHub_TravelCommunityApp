import 'package:explorehub/core/waylo_brain.dart';
import 'package:explorehub/data/mock_data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('intents understand English, Bangla and Banglish', () {
    expect(intents('sajek kivabe jabo?'), contains(WIntent.route));
    expect(intents('সাজেক কীভাবে যাব'), contains(WIntent.route));
    expect(intents('ar budget koto?'), contains(WIntent.budget));
    expect(intents('kokhon jabo'), contains(WIntent.season));
    expect(intents('december e kothay ghurte jabo'), contains(WIntent.recommend));
    expect(intents('December e kothay beach e jabo'), contains(WIntent.recommend));
    expect(intents('sajek kivabe jabo'), isNot(contains(WIntent.recommend)));
    expect(intents('hi'), {WIntent.greet});
    expect(intents('How does SOS work?'), isNot(contains(WIntent.emergency)));
    expect(intents('weather in sylhet'), contains(WIntent.weather));
    expect(intents('3 din er plan'), contains(WIntent.plan));
    expect(wantsBangla('sajek kivabe jabo'), isTrue);
    expect(wantsBangla('How do I get to Sajek?'), isFalse);
  });

  test('finds the place, also by one word and in Bangla', () {
    expect(findPlace('sajek kivabe jabo', places)?.name, 'Sajek Valley');
    expect(findPlace('সাজেক কীভাবে যাব', places)?.name, 'Sajek Valley');
    expect(findPlace('How much will it cost?', places), isNull);
  });

  test('follow-up uses the last place', () {
    final p = lastPlace(['Sajek Valley, Rangamati\n[[place:${findPlace('sajek', places)!.id}]]', 'sajek kivabe jabo'], places);
    expect(p?.name, 'Sajek Valley');
  });

  test('seasons and months', () {
    expect(seasonMonths('October to April'), {10, 11, 12, 1, 2, 3, 4});
    expect(seasonMonths('March to May, October to November'), {3, 4, 5, 10, 11});
    expect(seasonMonths('May to Oct'), {5, 6, 7, 8, 9, 10});
    expect(seasonMonths('March to April, November'), {3, 4, 11});
    expect(monthIn('ডিসেম্বরে কোথায় যাব', DateTime(2026, 6)), 12);
    expect(monthIn('beach in december', DateTime(2026, 6)), 12);
  });

  test('place answers stay on what was asked and offer follow-ups', () {
    final p = findPlace('sajek', places)!;
    final a = placeAnswer(p, {WIntent.budget}, true);
    expect(a, contains('দৈনিক খরচ'));
    expect(a, isNot(contains('কীভাবে যাবেন:')));
    expect(a, contains('[[ask:কীভাবে যাব?]]'));
    expect(a, contains('[[plan:${p.id}]]'));
  });

  test('recommends places', () {
    final r = recommend('beach', places);
    expect(r, isNotEmpty);
    expect(r.every((p) => p.category == 'Beach'), isTrue);
    expect(recommendAnswer('beach', r, false), contains('[[place:'));
    expect(smallTalk({WIntent.greet}, false, 'Joy Das'), contains('Hi Joy'));
  });
}
