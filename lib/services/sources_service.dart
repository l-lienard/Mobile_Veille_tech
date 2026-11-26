import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models.dart';

/// Récupère des infos récentes et réelles depuis des API gratuites sans clé :
/// Hacker News (Algolia), DEV.to et les releases GitHub.
class SourcesService {
  SourcesService([http.Client? client]) : _client = client ?? http.Client();

  final http.Client _client;
  static const _timeout = Duration(seconds: 15);
  static const _headers = {
    'User-Agent': 'VeilleTech-App/1.0',
    'Accept': 'application/json',
  };

  Future<List<SourceArticle>> fetchAll(Language lang, int days) async {
    final since = DateTime.now().subtract(Duration(days: days));
    final futures = <Future<List<SourceArticle>>>[
      for (final kw in lang.keywordList.take(3))
        _safe(() => _hackerNews(kw, since)),
      if (lang.devtoTag.trim().isNotEmpty)
        _safe(() => _devto(lang.devtoTag.trim(), days)),
      if (lang.githubRepo.trim().isNotEmpty)
        _safe(() => _github(lang.githubRepo.trim(), since)),
    ];

    final results = await Future.wait(futures);
    final seen = <String>{};
    final all = <SourceArticle>[];
    for (final list in results) {
      for (final a in list) {
        if (seen.add(a.url)) all.add(a);
      }
    }
    all.sort((a, b) {
      final da = a.date ?? DateTime(2000);
      final db = b.date ?? DateTime(2000);
      return db.compareTo(da);
    });
    return all.take(40).toList();
  }

  Future<List<SourceArticle>> _safe(
      Future<List<SourceArticle>> Function() fetch) async {
    try {
      return await fetch();
    } catch (_) {
      // Une source en panne ne doit pas bloquer la veille.
      return <SourceArticle>[];
    }
  }

  Future<List<SourceArticle>> _hackerNews(String keyword, DateTime since) async {
    final ts = since.millisecondsSinceEpoch ~/ 1000;
    final uri = Uri.https('hn.algolia.com', '/api/v1/search', {
      'query': keyword,
      'tags': 'story',
      'numericFilters': 'created_at_i>$ts,points>10',
      'hitsPerPage': '15',
    });
    final res = await _client.get(uri, headers: _headers).timeout(_timeout);
    if (res.statusCode != 200) return [];
    final data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    final hits = (data['hits'] as List?) ?? const [];
    return hits.whereType<Map>().map((h) {
      final id = h['objectID']?.toString() ?? '';
      final url = (h['url'] as String?)?.isNotEmpty == true
          ? h['url'] as String
          : 'https://news.ycombinator.com/item?id=$id';
      final points = h['points'] ?? 0;
      return SourceArticle(
        title: (h['title'] ?? '').toString(),
        url: url,
        origin: 'Hacker News',
        date: DateTime.tryParse((h['created_at'] ?? '').toString()),
        snippet: '$points points',
      );
    }).where((a) => a.title.isNotEmpty).toList();
  }

  Future<List<SourceArticle>> _devto(String tag, int days) async {
    final uri = Uri.https('dev.to', '/api/articles', {
      'tag': tag,
      'top': '$days',
      'per_page': '15',
    });
    final res = await _client.get(uri, headers: _headers).timeout(_timeout);
    if (res.statusCode != 200) return [];
    final list = jsonDecode(utf8.decode(res.bodyBytes)) as List;
    return list.whereType<Map>().map((a) {
      return SourceArticle(
        title: (a['title'] ?? '').toString(),
        url: (a['url'] ?? '').toString(),
        origin: 'DEV',
        date: DateTime.tryParse((a['published_at'] ?? '').toString()),
        snippet: _cut((a['description'] ?? '').toString(), 300),
      );
    }).where((a) => a.title.isNotEmpty && a.url.isNotEmpty).toList();
  }

  Future<List<SourceArticle>> _github(String repo, DateTime since) async {
    final uri = Uri.https('api.github.com', '/repos/$repo/releases', {
      'per_page': '10',
    });
    final res = await _client.get(uri, headers: {
      ..._headers,
      'Accept': 'application/vnd.github+json',
    }).timeout(_timeout);
    if (res.statusCode != 200) return [];
    final list = (jsonDecode(utf8.decode(res.bodyBytes)) as List)
        .whereType<Map>()
        .toList();

    final releases = list.map((r) {
      final name = (r['name'] as String?)?.isNotEmpty == true
          ? r['name'] as String
          : (r['tag_name'] ?? '').toString();
      final pre = r['prerelease'] == true ? ' (pré-version)' : '';
      return SourceArticle(
        title: 'Release $repo : $name$pre',
        url: (r['html_url'] ?? '').toString(),
        origin: 'GitHub',
        date: DateTime.tryParse((r['published_at'] ?? '').toString()),
        snippet: _cut((r['body'] ?? '').toString(), 700),
      );
    }).toList();

    final recent =
        releases.where((r) => r.date != null && r.date!.isAfter(since)).toList();
    // Si rien de neuf sur la période, on garde la dernière release pour le contexte.
    if (recent.isEmpty && releases.isNotEmpty) return [releases.first];
    return recent;
  }

  static String _cut(String s, int max) {
    final clean = s.replaceAll(RegExp(r'\s+'), ' ').trim();
    return clean.length <= max ? clean : '${clean.substring(0, max)}…';
  }
}
