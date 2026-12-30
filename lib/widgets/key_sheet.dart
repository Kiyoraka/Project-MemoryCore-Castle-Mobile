import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/key_vault.dart';
import '../data/memory_scope.dart';
import '../screens/manual_screen.dart';
import '../theme/castle_theme.dart';
import 'castle_page.dart';
import 'glass.dart';
import 'glass_field.dart';

/// Asks for one of the member's keys and locks it. [test] tries it first and gives back what is wrong, or nothing.
Future<void> openKeySheet(
  BuildContext context,
  KeyName name, {
  required String about,
  required String manualPage,
  Future<String?> Function(String key)? test,
}) => showCastleSheet<void>(context, (_) => _KeyForm(name: name, about: about, manualPage: manualPage, test: test));

class _KeyForm extends StatefulWidget {
  const _KeyForm({required this.name, required this.about, required this.manualPage, this.test});

  final KeyName name;
  final String about;

  /// The page that shows how to get this key.
  final String manualPage;
  final Future<String?> Function(String key)? test;

  @override
  State<_KeyForm> createState() => _KeyFormState();
}

class _KeyFormState extends State<_KeyForm> {
  final _key = TextEditingController();
  var _busy = false;
  String? _problem;

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final words = (await Clipboard.getData(Clipboard.kTextPlain))?.text?.trim();
    if (!mounted || words == null || words.isEmpty) return;
    setState(() {
      _key.text = words;
      _problem = null;
    });
  }

  Future<void> _save() async {
    final keys = MemoryScope.of(context).keys;
    final key = _key.text.trim();
    setState(() {
      _busy = true;
      _problem = null;
    });
    String? problem;
    try {
      problem = await widget.test?.call(key);
      if (problem == null) await keys.save(widget.name, key);
    } on PlatformException {
      problem = 'This phone could not lock the key, so it was not kept.';
    }
    if (!mounted) return;
    if (problem == null) return Navigator.pop(context);
    setState(() {
      _busy = false;
      _problem = problem;
    });
  }

  Future<void> _remove() async {
    await MemoryScope.of(context).keys.remove(widget.name);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final keys = MemoryScope.of(context).keys;
    final had = keys.has(widget.name);
    final tail = keys.tail(widget.name);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('${widget.name.from} key', style: theme.title),
        const SizedBox(height: 4),
        Text(widget.about, style: theme.bodySoft),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            onPressed: () => openManualPage(context, widget.manualPage),
            child: Text('How do I get one?', style: theme.body.copyWith(color: theme.accent)),
          ),
        ),
        if (had) ...[
          const SizedBox(height: 12),
          Text(
            tail == null || tail.isEmpty ? 'A key is kept here.' : 'The key kept here ends in $tail.',
            style: theme.body,
          ),
        ],
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: GlassField(
                controller: _key,
                hint: had ? 'A new key' : 'Your key',
                hidden: true,
                onChanged: (_) => setState(() => _problem = null),
              ),
            ),
            TextButton(
              onPressed: _busy ? null : _paste,
              child: Text('Paste', style: theme.body.copyWith(color: theme.accent)),
            ),
          ],
        ),
        if (_problem case final problem?)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Semantics(liveRegion: true, child: Text(problem, style: theme.body)),
          ),
        const SizedBox(height: 16),
        AccentButton(
          label: _busy ? 'One moment...' : (widget.test == null ? 'Keep it' : 'Test and keep it'),
          onPressed: _busy || _key.text.trim().isEmpty ? null : _save,
        ),
        const SizedBox(height: 12),
        Text(
          'It is locked by this phone and is never in a backup. If you lose the phone, cancel the key at '
          '${widget.name.site}.',
          style: theme.bodySoft,
        ),
        if (had)
          TextButton(
            onPressed: _busy ? null : _remove,
            child: Text('Remove the key', style: theme.body.copyWith(color: theme.textSoft)),
          ),
      ],
    );
  }
}
