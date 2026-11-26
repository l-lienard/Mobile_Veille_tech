import 'package:flutter/material.dart';

import '../models.dart';
import '../storage.dart';
import '../utils.dart';
import 'language_edit_dialog.dart';
import 'language_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.state});

  final AppState state;

  void _openSettings(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => SettingsScreen(state: state)),
    );
  }

  Future<void> _addLanguage(BuildContext context) async {
    final lang = await showLanguageEditDialog(context);
    if (lang != null) await state.upsertLanguage(lang);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final theme = Theme.of(context);
        return Scaffold(
          appBar: AppBar(
            title: const Text('Veille Tech'),
            actions: [
              IconButton(
                tooltip: 'Réglages',
                icon: const Icon(Icons.settings_outlined),
                onPressed: () => _openSettings(context),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _addLanguage(context),
            icon: const Icon(Icons.add),
            label: const Text('Ajouter'),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
            children: [
              if (state.apiKey.isEmpty)
                Card(
                  color: theme.colorScheme.tertiaryContainer,
                  child: ListTile(
                    leading: const Icon(Icons.key),
                    title: const Text('Configure ta clé IA gratuite'),
                    subtitle: const Text(
                        'Il faut une clé Google Gemini (gratuite) pour générer la veille.'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _openSettings(context),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
                child: Text(
                  'Tes sujets suivis · période : ${state.periodDays} jours',
                  style: theme.textTheme.titleSmall,
                ),
              ),
              if (state.languages.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Aucun langage suivi. Appuie sur « Ajouter ».',
                    textAlign: TextAlign.center,
                  ),
                ),
              for (final lang in state.languages)
                _LanguageCard(
                  lang: lang,
                  report: state.reports[lang.id],
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          LanguageScreen(state: state, languageId: lang.id),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _LanguageCard extends StatelessWidget {
  const _LanguageCard({required this.lang, required this.report, required this.onTap});

  final Language lang;
  final Report? report;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = Color(lang.colorValue);
    final r = report;
    final subtitle = r == null
        ? 'Pas encore de veille'
        : 'Mise à jour ${timeAgo(r.generatedAt)}'
            '${r.summary.isNotEmpty ? '\n${r.summary}' : ''}';
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: CircleAvatar(
          backgroundColor: color,
          foregroundColor: Colors.white,
          child: Text(
            lang.name.isEmpty ? '?' : lang.name.characters.first.toUpperCase(),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        title: Text(lang.name, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle, maxLines: 3, overflow: TextOverflow.ellipsis),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}
