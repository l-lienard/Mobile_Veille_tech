import 'package:flutter/material.dart';

import '../models.dart';
import '../services/veille_service.dart';
import '../storage.dart';
import '../utils.dart';
import 'language_edit_dialog.dart';
import 'settings_screen.dart';

class LanguageScreen extends StatefulWidget {
  const LanguageScreen({super.key, required this.state, required this.languageId});

  final AppState state;
  final String languageId;

  @override
  State<LanguageScreen> createState() => _LanguageScreenState();
}

class _LanguageScreenState extends State<LanguageScreen> {
  final _service = VeilleService();
  bool _loading = false;
  String _step = '';
  String? _error;

  AppState get state => widget.state;

  Future<void> _generate() async {
    final lang = state.languageById(widget.languageId);
    if (lang == null || _loading) return;
    if (state.apiKey.isEmpty) {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => SettingsScreen(state: state)),
      );
      if (state.apiKey.isEmpty) return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _step = 'Préparation…';
    });
    try {
      final report = await _service.run(
        language: lang,
        categories: state.categories,
        periodDays: state.periodDays,
        apiKey: state.apiKey,
        model: state.model,
        useSearch: state.useSearch,
        onStep: (s) {
          if (mounted) setState(() => _step = s);
        },
      );
      await state.saveReport(lang.id, report);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _edit(Language lang) async {
    final updated = await showLanguageEditDialog(context, existing: lang);
    if (updated != null) await state.upsertLanguage(updated);
  }

  Future<void> _delete(Language lang) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Supprimer « ${lang.name} » ?'),
        content: const Text('Sa veille enregistrée sera aussi supprimée.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annuler')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok == true) {
      await state.removeLanguage(lang.id);
      if (mounted) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final lang = state.languageById(widget.languageId);
        if (lang == null) {
          return const Scaffold(body: Center(child: Text('Sujet supprimé')));
        }
        final report = state.reports[lang.id];
        return Scaffold(
          appBar: AppBar(
            title: Text(lang.name),
            actions: [
              IconButton(
                tooltip: 'Actualiser',
                icon: const Icon(Icons.refresh),
                onPressed: _loading ? null : _generate,
              ),
              PopupMenuButton<String>(
                onSelected: (v) {
                  if (v == 'edit') _edit(lang);
                  if (v == 'delete') _delete(lang);
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Modifier le sujet')),
                  PopupMenuItem(value: 'delete', child: Text('Supprimer')),
                ],
              ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: _generate,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 32),
              children: [
                if (_loading) _LoadingCard(step: _step),
                if (_error != null) _ErrorCard(message: _error!, onRetry: _generate),
                if (report == null && !_loading) _EmptyState(onGenerate: _generate),
                if (report != null) ..._buildReport(context, report),
              ],
            ),
          ),
        );
      },
    );
  }

  List<Widget> _buildReport(BuildContext context, Report r) {
    final theme = Theme.of(context);
    return [
      if (r.summary.isNotEmpty)
        Card(
          color: theme.colorScheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("L'essentiel (${r.periodDays} derniers jours)",
                    style: theme.textTheme.titleMedium?.copyWith(
                        color: theme.colorScheme.onPrimaryContainer,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(r.summary,
                    style: TextStyle(color: theme.colorScheme.onPrimaryContainer)),
              ],
            ),
          ),
        ),
      if (r.rawText.isNotEmpty)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: SelectableText(r.rawText),
          ),
        ),
      for (final cat in r.categories) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 20, 4, 6),
          child: Row(
            children: [
              Expanded(
                child: Text(cat.name,
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold)),
              ),
              Text('${cat.items.length}', style: theme.textTheme.labelLarge),
            ],
          ),
        ),
        if (cat.items.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text('Rien de notable sur la période.',
                style: theme.textTheme.bodySmall),
          ),
        for (final item in cat.items) _ItemCard(item: item),
      ],
      const SizedBox(height: 16),
      _SourcesTile(title: 'Sources analysées', sources: r.articles),
      if (r.webSources.isNotEmpty)
        _SourcesTile(title: 'Pages web trouvées par Gemini', sources: r.webSources),
      Padding(
        padding: const EdgeInsets.all(8),
        child: Text(
          'Généré le ${formatDate(r.generatedAt)} · ${r.model}'
          '${r.usedSearch ? ' · recherche Google' : ''}\n'
          "Contenu résumé par une IA : vérifie les infos importantes via les liens.",
          style: theme.textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
      ),
    ];
  }
}

class _ItemCard extends StatelessWidget {
  const _ItemCard({required this.item});

  final ReportItem item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (Color bg, Color fg) = switch (item.importance) {
      'haute' => (theme.colorScheme.errorContainer, theme.colorScheme.onErrorContainer),
      'basse' => (
          theme.colorScheme.surfaceContainerHighest,
          theme.colorScheme.onSurfaceVariant
        ),
      _ => (theme.colorScheme.secondaryContainer, theme.colorScheme.onSecondaryContainer),
    };
    final hasLink = item.link.startsWith('http');
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: hasLink ? () => openLink(context, item.link) : null,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(item.title,
                        style: theme.textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.bold)),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(item.importance,
                        style: theme.textTheme.labelSmall?.copyWith(color: fg)),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(item.description),
              if (item.date.isNotEmpty || hasLink) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    if (item.date.isNotEmpty)
                      Text(item.date, style: theme.textTheme.bodySmall),
                    const Spacer(),
                    if (hasLink)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('Ouvrir la source',
                              style: theme.textTheme.labelMedium
                                  ?.copyWith(color: theme.colorScheme.primary)),
                          const SizedBox(width: 4),
                          Icon(Icons.open_in_new,
                              size: 14, color: theme.colorScheme.primary),
                        ],
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SourcesTile extends StatelessWidget {
  const _SourcesTile({required this.title, required this.sources});

  final String title;
  final List<SourceArticle> sources;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        title: Text('$title (${sources.length})'),
        children: [
          if (sources.isEmpty)
            const ListTile(title: Text('Aucune source récupérée.')),
          for (final s in sources)
            ListTile(
              dense: true,
              title: Text(s.title, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                [
                  s.origin,
                  if (s.date != null) formatDate(s.date!).substring(0, 10),
                ].join(' · '),
              ),
              trailing: const Icon(Icons.open_in_new, size: 18),
              onTap: () => openLink(context, s.url),
            ),
        ],
      ),
    );
  }
}

class _LoadingCard extends StatelessWidget {
  const _LoadingCard({required this.step});

  final String step;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const SizedBox(
                width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 3)),
            const SizedBox(width: 16),
            Expanded(child: Text(step)),
          ],
        ),
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(message,
                style: TextStyle(color: theme.colorScheme.onErrorContainer)),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(onPressed: onRetry, child: const Text('Réessayer')),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onGenerate});

  final VoidCallback onGenerate;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 64, horizontal: 24),
      child: Column(
        children: [
          Icon(Icons.auto_awesome,
              size: 56, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 16),
          const Text(
            "Lance la veille : l'appli récupère les dernières publications "
            "(Hacker News, DEV, GitHub, web) et l'IA les trie par catégorie.",
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: onGenerate,
            icon: const Icon(Icons.play_arrow),
            label: const Text('Générer la veille'),
          ),
        ],
      ),
    );
  }
}
