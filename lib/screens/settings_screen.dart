import 'package:flutter/material.dart';

import '../storage.dart';
import '../utils.dart';
import 'language_edit_dialog.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.state});

  final AppState state;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _key =
      TextEditingController(text: widget.state.apiKey);
  bool _showKey = false;

  AppState get state => widget.state;

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  Future<void> _addCategory() async {
    final name = await askText(context,
        title: 'Nouvelle catégorie', hint: 'ex : Performances, Tutos, Jobs…');
    if (name != null) await state.addCategory(name);
  }

  Future<void> _renameCategory(int index) async {
    final name = await askText(context,
        title: 'Renommer', initial: state.categories[index]);
    if (name != null) await state.renameCategory(index, name);
  }

  Widget _section(BuildContext context, String title) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
        child: Text(title,
            style: Theme.of(context)
                .textTheme
                .titleSmall
                ?.copyWith(color: Theme.of(context).colorScheme.primary)),
      );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final models = Map<String, String>.of(geminiModels);
        if (!models.containsKey(state.model)) models[state.model] = state.model;

        return Scaffold(
          appBar: AppBar(title: const Text('Réglages')),
          body: ListView(
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              _section(context, 'IA gratuite (Google Gemini)'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  controller: _key,
                  obscureText: !_showKey,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    labelText: 'Clé API Gemini',
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      icon: Icon(_showKey ? Icons.visibility_off : Icons.visibility),
                      onPressed: () => setState(() => _showKey = !_showKey),
                    ),
                  ),
                  onChanged: state.setApiKey,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 16, 0),
                child: Row(
                  children: [
                    TextButton.icon(
                      onPressed: () =>
                          openLink(context, 'https://aistudio.google.com/apikey'),
                      icon: const Icon(Icons.open_in_new, size: 18),
                      label: const Text('Obtenir une clé gratuite'),
                    ),
                    const Spacer(),
                    if (state.apiKey.isNotEmpty)
                      const Icon(Icons.check_circle, color: Colors.green, size: 20),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: DropdownMenu<String>(
                  initialSelection: state.model,
                  label: const Text('Modèle'),
                  expandedInsets: EdgeInsets.zero,
                  dropdownMenuEntries: [
                    for (final e in models.entries)
                      DropdownMenuEntry(value: e.key, label: e.value),
                  ],
                  onSelected: (v) {
                    if (v != null) state.setModel(v);
                  },
                ),
              ),
              SwitchListTile(
                title: const Text('Recherche Google en direct'),
                subtitle: const Text(
                    "Gemini cherche aussi sur le web. Gratuit avec Gemini 2.5 "
                    "(quota quotidien). Si un modèle la refuse, l'appli s'en passe."),
                value: state.useSearch,
                onChanged: state.setUseSearch,
              ),

              _section(context, 'Période analysée'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 7, label: Text('7 jours')),
                    ButtonSegment(value: 14, label: Text('14 jours')),
                    ButtonSegment(value: 30, label: Text('30 jours')),
                  ],
                  selected: {state.periodDays},
                  onSelectionChanged: (s) => state.setPeriod(s.first),
                ),
              ),

              _section(context, 'Catégories de la veille'),
              for (var i = 0; i < state.categories.length; i++)
                ListTile(
                  title: Text(state.categories[i]),
                  onTap: () => _renameCategory(i),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_upward),
                        onPressed: i == 0 ? null : () => state.moveCategory(i, -1),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: state.categories.length <= 1
                            ? null
                            : () => state.removeCategory(i),
                      ),
                    ],
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    TextButton.icon(
                      onPressed: _addCategory,
                      icon: const Icon(Icons.add),
                      label: const Text('Ajouter'),
                    ),
                    TextButton(
                      onPressed: state.resetCategories,
                      child: const Text('Par défaut'),
                    ),
                  ],
                ),
              ),

              _section(context, 'Langages / sujets suivis'),
              for (final lang in state.languages)
                ListTile(
                  leading: CircleAvatar(
                      radius: 10, backgroundColor: Color(lang.colorValue)),
                  title: Text(lang.name),
                  subtitle: Text(
                    [
                      'Mots-clés : ${lang.keywords}',
                      if (lang.devtoTag.isNotEmpty) 'DEV : #${lang.devtoTag}',
                      if (lang.githubRepo.isNotEmpty) 'GitHub : ${lang.githubRepo}',
                    ].join('\n'),
                  ),
                  isThreeLine: true,
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => state.removeLanguage(lang.id),
                  ),
                  onTap: () async {
                    final updated =
                        await showLanguageEditDialog(context, existing: lang);
                    if (updated != null) await state.upsertLanguage(updated);
                  },
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () async {
                      final lang = await showLanguageEditDialog(context);
                      if (lang != null) await state.upsertLanguage(lang);
                    },
                    icon: const Icon(Icons.add),
                    label: const Text('Ajouter un langage'),
                  ),
                ),
              ),

              _section(context, 'Données'),
              ListTile(
                leading: const Icon(Icons.delete_sweep_outlined),
                title: const Text('Effacer les veilles enregistrées'),
                onTap: () async {
                  await state.clearReports();
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Veilles effacées')),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
