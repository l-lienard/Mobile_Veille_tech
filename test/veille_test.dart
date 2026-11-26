import 'package:flutter_test/flutter_test.dart';
import 'package:veille_tech/services/veille_service.dart';

void main() {
  test('lit un JSON entouré de texte et de balises markdown', () {
    const text = 'Voici :\n```json\n{"resume":"ok","categories":[{"nom":"Sécurité",'
        '"items":[{"titre":"A","description":"B","importance":"haute"}]}]}\n```';
    final r = VeilleService.parseReport(
      text,
      articles: const [],
      webSources: const [],
      model: 'test',
      periodDays: 7,
      usedSearch: false,
      expectedCategories: const ['Sécurité', 'Bonnes pratiques'],
    );
    expect(r.summary, 'ok');
    expect(r.categories.length, 2);
    expect(r.categories.first.items.first.importance, 'haute');
  });

  test('garde le texte brut si pas de JSON', () {
    final r = VeilleService.parseReport(
      'pas de json',
      articles: const [],
      webSources: const [],
      model: 'test',
      periodDays: 7,
      usedSearch: false,
    );
    expect(r.rawText, 'pas de json');
  });
}
