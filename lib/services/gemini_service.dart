import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models.dart';

class GeminiException implements Exception {
  GeminiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class GeminiResult {
  GeminiResult({required this.text, required this.webSources});

  final String text;
  final List<SourceArticle> webSources;
}

/// Appel direct à l'API Google Gemini (offre gratuite via une clé AI Studio).
class GeminiService {
  GeminiService([http.Client? client]) : _client = client ?? http.Client();

  final http.Client _client;

  Future<GeminiResult> generate({
    required String apiKey,
    required String model,
    required String prompt,
    required bool useSearch,
  }) async {
    final uri = Uri.https(
      'generativelanguage.googleapis.com',
      '/v1beta/models/$model:generateContent',
    );

    final body = <String, dynamic>{
      'contents': [
        {
          'role': 'user',
          'parts': [
            {'text': prompt},
          ],
        },
      ],
      'generationConfig': <String, dynamic>{
        'temperature': 0.4,
        if (!useSearch) 'responseMimeType': 'application/json',
      },
      if (useSearch)
        'tools': [
          {'google_search': <String, dynamic>{}},
        ],
    };

    final http.Response res;
    try {
      res = await _client
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'x-goog-api-key': apiKey,
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 120));
    } catch (e) {
      throw GeminiException(
          "Impossible de joindre l'IA. Vérifie ta connexion internet.");
    }

    final decoded = _tryDecode(res.bodyBytes);

    if (res.statusCode != 200) {
      final apiMsg = decoded is Map && decoded['error'] is Map
          ? (decoded['error']['message'] ?? '').toString()
          : '';
      throw GeminiException(_friendlyError(res.statusCode, apiMsg),
          statusCode: res.statusCode);
    }

    if (decoded is! Map) {
      throw GeminiException("Réponse de l'IA illisible.");
    }

    final candidates = (decoded['candidates'] as List?) ?? const [];
    if (candidates.isEmpty) {
      throw GeminiException(
          "L'IA n'a rien renvoyé (contenu bloqué ou quota). Réessaie plus tard.");
    }
    final first = Map<String, dynamic>.from(candidates.first as Map);
    final content = first['content'];
    final parts = content is Map ? (content['parts'] as List?) ?? const [] : const [];

    final buffer = StringBuffer();
    for (final p in parts.whereType<Map>()) {
      if (p['thought'] == true) continue; // on ignore la "réflexion" interne
      final t = p['text'];
      if (t is String) buffer.write(t);
    }

    final webSources = <SourceArticle>[];
    final meta = first['groundingMetadata'];
    if (meta is Map) {
      final chunks = (meta['groundingChunks'] as List?) ?? const [];
      for (final c in chunks.whereType<Map>()) {
        final web = c['web'];
        if (web is Map && web['uri'] is String) {
          webSources.add(SourceArticle(
            title: (web['title'] ?? web['uri']).toString(),
            url: web['uri'] as String,
            origin: 'Web (Google)',
          ));
        }
      }
    }

    final text = buffer.toString().trim();
    if (text.isEmpty) {
      throw GeminiException("L'IA a renvoyé une réponse vide. Réessaie.");
    }
    return GeminiResult(text: text, webSources: webSources);
  }

  static Object? _tryDecode(List<int> bytes) {
    try {
      return jsonDecode(utf8.decode(bytes));
    } catch (_) {
      return null;
    }
  }

  static String _friendlyError(int code, String apiMsg) {
    switch (code) {
      case 400:
        if (apiMsg.toLowerCase().contains('api key')) {
          return 'Clé API invalide. Vérifie-la dans les réglages.';
        }
        return 'Requête refusée par Gemini : $apiMsg';
      case 403:
        return 'Accès refusé : clé API invalide ou API non activée. ($apiMsg)';
      case 404:
        return "Modèle introuvable. Choisis-en un autre dans les réglages.";
      case 429:
        return 'Quota gratuit atteint pour le moment. Attends un peu '
            '(limite par minute) ou réessaie demain, ou change de modèle.';
      case 500:
      case 503:
        return 'Gemini est surchargé. Réessaie dans quelques instants.';
      default:
        return 'Erreur Gemini ($code) : $apiMsg';
    }
  }
}
