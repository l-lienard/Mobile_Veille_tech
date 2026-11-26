import 'package:flutter/material.dart';

import '../models.dart';

const languageColors = <int>[
  0xFF3949AB,
  0xFF0277BD,
  0xFF00897B,
  0xFF2E7D32,
  0xFFF9A825,
  0xFFD84315,
  0xFFC62828,
  0xFFAD1457,
  0xFF6A1B9A,
  0xFF5E35B1,
  0xFF455A64,
];

/// Ouvre le formulaire d'ajout / modification d'un langage.
/// Renvoie le langage modifié, ou null si annulé.
Future<Language?> showLanguageEditDialog(BuildContext context,
    {Language? existing}) {
  return showDialog<Language>(
    context: context,
    builder: (_) => _LanguageEditDialog(existing: existing),
  );
}

class _LanguageEditDialog extends StatefulWidget {
  const _LanguageEditDialog({this.existing});

  final Language? existing;

  @override
  State<_LanguageEditDialog> createState() => _LanguageEditDialogState();
}

class _LanguageEditDialogState extends State<_LanguageEditDialog> {
  late final TextEditingController _name;
  late final TextEditingController _keywords;
  late final TextEditingController _devto;
  late final TextEditingController _github;
  late int _color;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _name = TextEditingController(text: e?.name ?? '');
    _keywords = TextEditingController(text: e?.keywords ?? '');
    _devto = TextEditingController(text: e?.devtoTag ?? '');
    _github = TextEditingController(text: e?.githubRepo ?? '');
    _color = e?.colorValue ?? languageColors.first;
  }

  @override
  void dispose() {
    _name.dispose();
    _keywords.dispose();
    _devto.dispose();
    _github.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Donne un nom');
      return;
    }
    final repo = _github.text.trim();
    if (repo.isNotEmpty && !RegExp(r'^[\w.-]+/[\w.-]+$').hasMatch(repo)) {
      setState(() => _error = 'Dépôt GitHub au format owner/repo');
      return;
    }
    final keywords = _keywords.text.trim().isEmpty ? name : _keywords.text.trim();
    final lang = Language(
      id: widget.existing?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
      name: name,
      keywords: keywords,
      devtoTag: _devto.text.trim().toLowerCase().replaceAll('#', ''),
      githubRepo: repo,
      colorValue: _color,
    );
    Navigator.pop(context, lang);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existing == null ? 'Ajouter un sujet' : 'Modifier'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _name,
              autofocus: widget.existing == null,
              decoration: InputDecoration(
                labelText: 'Nom (ex : Rust)',
                errorText: _error,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _keywords,
              decoration: const InputDecoration(
                labelText: 'Mots-clés (séparés par des virgules)',
                hintText: 'Rust, Cargo',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _devto,
              decoration: const InputDecoration(
                labelText: 'Tag DEV.to (optionnel)',
                hintText: 'rust',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _github,
              decoration: const InputDecoration(
                labelText: 'Dépôt GitHub à suivre (optionnel)',
                hintText: 'rust-lang/rust',
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in languageColors)
                  GestureDetector(
                    onTap: () => setState(() => _color = c),
                    child: CircleAvatar(
                      radius: 16,
                      backgroundColor: Color(c),
                      child: _color == c
                          ? const Icon(Icons.check, size: 18, color: Colors.white)
                          : null,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(onPressed: _save, child: const Text('Enregistrer')),
      ],
    );
  }
}
