import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

/// Modèles Gemini proposés (tous ont une offre gratuite).
const geminiModels = <String, String>{
  'gemini-2.5-flash': 'Gemini 2.5 Flash (recommandé, recherche Google gratuite)',
  'gemini-2.5-flash-lite': 'Gemini 2.5 Flash-Lite (plus rapide)',
  'gemini-3.5-flash': 'Gemini 3.5 Flash (plus récent, sans recherche gratuite)',
  'gemini-3.1-flash-lite': 'Gemini 3.1 Flash-Lite (sans recherche gratuite)',
};

const defaultCategories = <String>[
  'Nouveautés & versions',
  'Bonnes pratiques',
  'Outils & librairies',
  'Sécurité',
  'Tendances à surveiller',
];

List<Language> defaultLanguages() => [
      Language(
        id: 'flutter',
        name: 'Flutter / Dart',
        keywords: 'Flutter, Dart',
        devtoTag: 'flutter',
        githubRepo: 'flutter/flutter',
        colorValue: 0xFF0277BD,
      ),
      Language(
        id: 'python',
        name: 'Python',
        keywords: 'Python',
        devtoTag: 'python',
        colorValue: 0xFF2E7D32,
      ),
      Language(
        id: 'php',
        name: 'PHP',
        keywords: 'PHP',
        devtoTag: 'php',
        githubRepo: 'php/php-src',
        colorValue: 0xFF5E35B1,
      ),
      Language(
        id: 'laravel',
        name: 'Laravel',
        keywords: 'Laravel',
        devtoTag: 'laravel',
        githubRepo: 'laravel/framework',
        colorValue: 0xFFD84315,
      ),
      Language(
        id: 'js',
        name: 'JavaScript / TypeScript',
        keywords: 'JavaScript, TypeScript',
        devtoTag: 'javascript',
        githubRepo: 'microsoft/TypeScript',
        colorValue: 0xFFF9A825,
      ),
      Language(
        id: 'csharp',
        name: 'C# / .NET',
        keywords: '.NET, csharp',
        devtoTag: 'csharp',
        githubRepo: 'dotnet/runtime',
        colorValue: 0xFF6A1B9A,
      ),
      Language(
        id: 'cyber',
        name: 'Cybersécurité',
        keywords: 'vulnerability, CVE, security',
        devtoTag: 'security',
        colorValue: 0xFFC62828,
      ),
    ];

/// État global de l'appli, sauvegardé sur le téléphone.
class AppState extends ChangeNotifier {
  late SharedPreferences _prefs;

  String apiKey = '';
  String model = 'gemini-2.5-flash';
  bool useSearch = true;
  int periodDays = 7;
  List<String> categories = List.of(defaultCategories);
  List<Language> languages = defaultLanguages();
  Map<String, Report> reports = {};

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    apiKey = _prefs.getString('apiKey') ?? '';
    model = _prefs.getString('model') ?? model;
    useSearch = _prefs.getBool('useSearch') ?? true;
    periodDays = _prefs.getInt('periodDays') ?? 7;
    categories = _prefs.getStringList('categories') ?? List.of(defaultCategories);

    final langs = _prefs.getString('languages');
    if (langs != null) {
      try {
        languages = (jsonDecode(langs) as List)
            .whereType<Map>()
            .map((m) => Language.fromJson(Map<String, dynamic>.from(m)))
            .toList();
      } catch (_) {
        languages = defaultLanguages();
      }
    }

    final reps = _prefs.getString('reports');
    if (reps != null) {
      try {
        final map = jsonDecode(reps) as Map<String, dynamic>;
        reports = map.map((k, v) =>
            MapEntry(k, Report.fromJson(Map<String, dynamic>.from(v as Map))));
      } catch (_) {
        reports = {};
      }
    }
  }

  Language? languageById(String id) {
    for (final l in languages) {
      if (l.id == id) return l;
    }
    return null;
  }

  // ---- Réglages IA ----

  Future<void> setApiKey(String value) async {
    apiKey = value.trim();
    await _prefs.setString('apiKey', apiKey);
    notifyListeners();
  }

  Future<void> setModel(String value) async {
    model = value;
    await _prefs.setString('model', value);
    notifyListeners();
  }

  Future<void> setUseSearch(bool value) async {
    useSearch = value;
    await _prefs.setBool('useSearch', value);
    notifyListeners();
  }

  Future<void> setPeriod(int days) async {
    periodDays = days;
    await _prefs.setInt('periodDays', days);
    notifyListeners();
  }

  // ---- Catégories ----

  Future<void> addCategory(String name) async {
    final n = name.trim();
    if (n.isEmpty || categories.contains(n)) return;
    categories = [...categories, n];
    await _saveCategories();
  }

  Future<void> renameCategory(int index, String name) async {
    final n = name.trim();
    if (n.isEmpty) return;
    categories = List.of(categories)..[index] = n;
    await _saveCategories();
  }

  Future<void> removeCategory(int index) async {
    categories = List.of(categories)..removeAt(index);
    await _saveCategories();
  }

  Future<void> moveCategory(int index, int delta) async {
    final target = index + delta;
    if (target < 0 || target >= categories.length) return;
    final list = List.of(categories);
    final item = list.removeAt(index);
    list.insert(target, item);
    categories = list;
    await _saveCategories();
  }

  Future<void> resetCategories() async {
    categories = List.of(defaultCategories);
    await _saveCategories();
  }

  Future<void> _saveCategories() async {
    await _prefs.setStringList('categories', categories);
    notifyListeners();
  }

  // ---- Langages ----

  Future<void> upsertLanguage(Language lang) async {
    final i = languages.indexWhere((l) => l.id == lang.id);
    if (i >= 0) {
      languages = List.of(languages)..[i] = lang;
    } else {
      languages = [...languages, lang];
    }
    await _saveLanguages();
  }

  Future<void> removeLanguage(String id) async {
    languages = languages.where((l) => l.id != id).toList();
    reports.remove(id);
    await _saveLanguages();
    await _saveReports();
  }

  Future<void> _saveLanguages() async {
    await _prefs.setString(
        'languages', jsonEncode(languages.map((l) => l.toJson()).toList()));
    notifyListeners();
  }

  // ---- Rapports (cache) ----

  Future<void> saveReport(String languageId, Report report) async {
    reports[languageId] = report;
    await _saveReports();
  }

  Future<void> clearReports() async {
    reports = {};
    await _saveReports();
  }

  Future<void> _saveReports() async {
    await _prefs.setString(
        'reports', jsonEncode(reports.map((k, v) => MapEntry(k, v.toJson()))));
    notifyListeners();
  }
}
