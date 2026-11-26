import 'dart:convert';

import '../models.dart';
import 'gemini_service.dart';
import 'sources_service.dart';

/// Orchestration : sources réelles -> prompt -> Gemini -> rapport structuré.
class VeilleService {
  VeilleService({SourcesService? sources, GeminiService? gemini})
      : _sources = sources ?? SourcesService(),
        _gemini = gemini ?? GeminiService();

  final SourcesService _sources;
  final GeminiService _gemini;

  Future<Report> run({
    required Language language,
    required List<String> categories,
    required int periodDays,
    required String apiKey,
    required String model,
    required bool useSearch,
    void Function(String step)? onStep,
  }) async {
    onStep?.call('Récupération des sources (Hacker News, DEV, GitHub)…');
    final articles = await _sources.fetchAll(language, periodDays);

    onStep?.call(useSearch
        ? "Recherche web et analyse par l'IA…"
        : "Analyse par l'IA…");

    var searchUsed = useSearch;
    GeminiResult result;
    try {
      result = await _gemini.generate(
        apiKey: apiKey,
        model: model,
        prompt: buildPrompt(
            language, categories, periodDays, articles, useSearch),
        useSearch: useSearch,
      );
    } on GeminiException catch (e) {
      // Certains modèles gratuits n'acceptent pas la recherche Google :
      // on réessaie automatiquement sans.
      if (useSearch && e.statusCode == 400 && !e.message.contains('Clé API')) {
        onStep?.call("Recherche web indisponible, analyse des sources seules…");
        searchUsed = false;
        result = await _gemini.generate(
          apiKey: apiKey,
          model: model,
          prompt:
              buildPrompt(language, categories, periodDays, articles, false),
          useSearch: false,
        );
      } else {
        rethrow;
      }
    }

    return parseReport(
      result.text,
      articles: articles,
      webSources: _dedupe(result.webSources),
      model: model,
      periodDays: periodDays,
      usedSearch: searchUsed,
      expectedCategories: categories,
    );
  }

  static String buildPrompt(
    Language lang,
    List<String> categories,
    int days,
    List<SourceArticle> articles,
    bool useSearch,
  ) {
    final now = DateTime.now();
    final today =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final b = StringBuffer()
      ..writeln(
          'Tu es un assistant de veille technologique pour un développeur francophone.')
      ..writeln('Sujet suivi : ${lang.name} (mots-clés : ${lang.keywords}).')
      ..writeln('Période : les $days derniers jours. Date du jour : $today.')
      ..writeln()
      ..writeln('Catégories à remplir, dans cet ordre exact :');
    for (final c in categories) {
      b.writeln('- $c');
    }
    b.writeln();

    if (articles.isEmpty) {
      b.writeln('Aucun article n\'a pu être récupéré automatiquement.');
    } else {
      b.writeln(
          'Articles et publications récents récupérés automatiquement (numéro, source, date, titre, lien, extrait) :');
      for (var i = 0; i < articles.length; i++) {
        final a = articles[i];
        final d = a.date == null
            ? 'date inconnue'
            : a.date!.toIso8601String().substring(0, 10);
        b.writeln(
            '[${i + 1}] ${a.origin} | $d | ${a.title} | ${a.url}${a.snippet.isEmpty ? '' : ' | ${a.snippet}'}');
      }
    }
    b.writeln();

    if (useSearch) {
      b.writeln(
          'Utilise aussi la recherche Google pour trouver les nouveautés récentes et fiables '
          '(blogs officiels, notes de version, documentation) sur ce sujet pendant la période.');
    }

    b
      ..writeln('Règles :')
      ..writeln('- Réponds en français, de façon concrète et utile pour un développeur.')
      ..writeln(
          "- N'invente rien : utilise uniquement les sources ci-dessus${useSearch ? ' ou tes résultats de recherche' : ''}. "
          'Si une catégorie n\'a rien de pertinent, laisse sa liste "items" vide.')
      ..writeln('- Ignore ce qui est hors sujet (homonymes, actualité sans rapport).')
      ..writeln(
          '- Pour chaque élément : un titre court, une explication de 2 à 3 phrases '
          '(ce que ça change et comment l\'appliquer), une importance ("haute", "moyenne" ou "basse"), '
          'le lien de la source si tu l\'as, et la date (AAAA-MM-JJ) si connue.')
      ..writeln('- 5 éléments maximum par catégorie, les plus importants d\'abord.')
      ..writeln()
      ..writeln(
          'Réponds UNIQUEMENT avec un objet JSON valide, sans texte autour ni balises markdown, de cette forme :')
      ..writeln(_jsonExample);
    return b.toString();
  }

  static const _jsonExample =
      '{"resume":"2-3 phrases sur l\'essentiel de la période",'
      '"categories":[{"nom":"Nom de la catégorie","items":[{"titre":"...",'
      '"description":"...","importance":"haute","lien":"https://...","date":"2026-01-31"}]}]}';

  /// Transforme la réponse texte de l'IA en [Report]. Tolère les balises
  /// ```json et le texte autour du JSON.
  static Report parseReport(
    String text, {
    required List<SourceArticle> articles,
    required List<SourceArticle> webSources,
    required String model,
    required int periodDays,
    required bool usedSearch,
    List<String> expectedCategories = const [],
  }) {
    final start = text.indexOf('{');
    final end = text.lastIndexOf('}');
    if (start >= 0 && end > start) {
      try {
        final data = jsonDecode(text.substring(start, end + 1));
        if (data is Map) {
          final map = Map<String, dynamic>.from(data);
          var cats = ((map['categories'] as List?) ?? const [])
              .whereType<Map>()
              .map((m) => ReportCategory.fromJson(Map<String, dynamic>.from(m)))
              .toList();
          // Ajoute les catégories attendues que l'IA aurait oubliées.
          final names = cats.map((c) => c.name.toLowerCase()).toSet();
          for (final c in expectedCategories) {
            if (!names.contains(c.toLowerCase())) {
              cats = [...cats, ReportCategory(name: c, items: [])];
            }
          }
          return Report(
            summary: (map['resume'] ?? map['summary'] ?? '').toString(),
            categories: cats,
            articles: articles,
            webSources: webSources,
            generatedAt: DateTime.now(),
            model: model,
            periodDays: periodDays,
            usedSearch: usedSearch,
          );
        }
      } catch (_) {
        // On tombe sur l'affichage brut ci-dessous.
      }
    }
    return Report(
      summary: '',
      categories: const [],
      articles: articles,
      webSources: webSources,
      generatedAt: DateTime.now(),
      model: model,
      periodDays: periodDays,
      rawText: text,
      usedSearch: usedSearch,
    );
  }

  static List<SourceArticle> _dedupe(List<SourceArticle> list) {
    final seen = <String>{};
    return list.where((a) => seen.add(a.url)).toList();
  }
}
