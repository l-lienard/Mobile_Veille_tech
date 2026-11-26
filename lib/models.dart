/// Modèles de données de l'appli (langages suivis, articles sources, rapports).
library;

/// Un langage / sujet suivi, configurable dans les réglages.
class Language {
  Language({
    required this.id,
    required this.name,
    required this.keywords,
    this.devtoTag = '',
    this.githubRepo = '',
    this.colorValue = 0xFF3949AB,
  });

  final String id;
  String name;

  /// Mots-clés séparés par des virgules (recherche Hacker News + contexte IA).
  String keywords;

  /// Tag DEV.to (ex : "flutter"), optionnel.
  String devtoTag;

  /// Dépôt GitHub "owner/repo" dont on suit les releases, optionnel.
  String githubRepo;

  int colorValue;

  List<String> get keywordList => keywords
      .split(',')
      .map((k) => k.trim())
      .where((k) => k.isNotEmpty)
      .toList();

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'keywords': keywords,
        'devtoTag': devtoTag,
        'githubRepo': githubRepo,
        'colorValue': colorValue,
      };

  factory Language.fromJson(Map<String, dynamic> j) => Language(
        id: j['id'] as String,
        name: (j['name'] ?? '') as String,
        keywords: (j['keywords'] ?? '') as String,
        devtoTag: (j['devtoTag'] ?? '') as String,
        githubRepo: (j['githubRepo'] ?? '') as String,
        colorValue: (j['colorValue'] ?? 0xFF3949AB) as int,
      );
}

/// Un article / une publication récupéré(e) depuis une source réelle.
class SourceArticle {
  SourceArticle({
    required this.title,
    required this.url,
    required this.origin,
    this.date,
    this.snippet = '',
  });

  final String title;
  final String url;

  /// "Hacker News", "DEV", "GitHub", "Web (Google)".
  final String origin;
  final DateTime? date;
  final String snippet;

  Map<String, dynamic> toJson() => {
        'title': title,
        'url': url,
        'origin': origin,
        'date': date?.toIso8601String(),
        'snippet': snippet,
      };

  factory SourceArticle.fromJson(Map<String, dynamic> j) => SourceArticle(
        title: (j['title'] ?? '') as String,
        url: (j['url'] ?? '') as String,
        origin: (j['origin'] ?? '') as String,
        date: j['date'] == null ? null : DateTime.tryParse(j['date'] as String),
        snippet: (j['snippet'] ?? '') as String,
      );
}

/// Un élément de veille produit par l'IA.
class ReportItem {
  ReportItem({
    required this.title,
    required this.description,
    this.importance = 'moyenne',
    this.link = '',
    this.date = '',
  });

  final String title;
  final String description;

  /// "haute", "moyenne" ou "basse".
  final String importance;
  final String link;
  final String date;

  Map<String, dynamic> toJson() => {
        'titre': title,
        'description': description,
        'importance': importance,
        'lien': link,
        'date': date,
      };

  factory ReportItem.fromJson(Map<String, dynamic> j) => ReportItem(
        title: (j['titre'] ?? j['title'] ?? '').toString(),
        description: (j['description'] ?? '').toString(),
        importance: (j['importance'] ?? 'moyenne').toString().toLowerCase(),
        link: (j['lien'] ?? j['link'] ?? '').toString(),
        date: (j['date'] ?? '').toString(),
      );
}

class ReportCategory {
  ReportCategory({required this.name, required this.items});

  final String name;
  final List<ReportItem> items;

  Map<String, dynamic> toJson() => {
        'nom': name,
        'items': items.map((i) => i.toJson()).toList(),
      };

  factory ReportCategory.fromJson(Map<String, dynamic> j) => ReportCategory(
        name: (j['nom'] ?? j['name'] ?? '').toString(),
        items: ((j['items'] as List?) ?? const [])
            .whereType<Map>()
            .map((m) => ReportItem.fromJson(Map<String, dynamic>.from(m)))
            .toList(),
      );
}

/// Le rapport de veille complet d'un langage.
class Report {
  Report({
    required this.summary,
    required this.categories,
    required this.articles,
    required this.webSources,
    required this.generatedAt,
    required this.model,
    this.periodDays = 7,
    this.rawText = '',
    this.usedSearch = false,
  });

  final String summary;
  final List<ReportCategory> categories;

  /// Articles récupérés depuis HN / DEV / GitHub.
  final List<SourceArticle> articles;

  /// Pages trouvées par la recherche Google de Gemini.
  final List<SourceArticle> webSources;
  final DateTime generatedAt;
  final String model;
  final int periodDays;

  /// Texte brut si l'IA n'a pas renvoyé de JSON exploitable.
  final String rawText;
  final bool usedSearch;

  Map<String, dynamic> toJson() => {
        'summary': summary,
        'categories': categories.map((c) => c.toJson()).toList(),
        'articles': articles.map((a) => a.toJson()).toList(),
        'webSources': webSources.map((a) => a.toJson()).toList(),
        'generatedAt': generatedAt.toIso8601String(),
        'model': model,
        'periodDays': periodDays,
        'rawText': rawText,
        'usedSearch': usedSearch,
      };

  factory Report.fromJson(Map<String, dynamic> j) {
    List<SourceArticle> list(String key) => ((j[key] as List?) ?? const [])
        .whereType<Map>()
        .map((m) => SourceArticle.fromJson(Map<String, dynamic>.from(m)))
        .toList();
    return Report(
      summary: (j['summary'] ?? '') as String,
      categories: ((j['categories'] as List?) ?? const [])
          .whereType<Map>()
          .map((m) => ReportCategory.fromJson(Map<String, dynamic>.from(m)))
          .toList(),
      articles: list('articles'),
      webSources: list('webSources'),
      generatedAt:
          DateTime.tryParse((j['generatedAt'] ?? '') as String) ?? DateTime.now(),
      model: (j['model'] ?? '') as String,
      periodDays: (j['periodDays'] ?? 7) as int,
      rawText: (j['rawText'] ?? '') as String,
      usedSearch: (j['usedSearch'] ?? false) as bool,
    );
  }
}
