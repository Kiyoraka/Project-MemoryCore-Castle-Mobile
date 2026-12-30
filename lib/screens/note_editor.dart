import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/kept.dart';
import '../theme/castle_theme.dart';
import '../widgets/castle_page.dart';
import '../widgets/glass.dart';
import 'keeps_on_leave.dart';

Future<void> openNoteEditor(BuildContext context, {Note? note}) =>
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => NoteEditorScreen(note: note)));

/// One note. It is kept when it is left.
class NoteEditorScreen extends StatefulWidget {
  const NoteEditorScreen({super.key, this.note});

  final Note? note;

  @override
  State<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends State<NoteEditorScreen> with KeepsOnLeave {
  late final _uid = widget.note?.uid ?? newUid();
  late final _words = TextEditingController(text: widget.note?.words);
  late Note? _kept = widget.note;

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  @override
  Future<void> keep() async {
    final words = _words.text.trim();
    if (words.isEmpty) {
      if (_kept != null) await memory.notes.remove(_uid);
      _kept = null;
    } else if (words != _kept?.words) {
      final note = _kept = Note(uid: _uid, words: words);
      await memory.notes.put(note);
    }
  }

  Future<void> _delete() async {
    final kept = _kept;
    final memory = this.memory;
    leaveWithoutKeeping();
    if (kept == null) return;
    sayLine(context, 'Note deleted.', action: 'Undo', onAction: () => unawaited(memory.notes.put(kept)));
    await memory.notes.remove(_uid);
  }

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return keepingScope(
      CastlePage(
        title: 'Note',
        actions: [
          if (_kept != null)
            IconButton(
              tooltip: 'Delete note',
              icon: Icon(Icons.delete_outline_rounded, color: theme.textSoft),
              onPressed: _delete,
            ),
          IconButton(
            tooltip: 'Done',
            icon: Icon(Icons.check_rounded, color: theme.accent),
            onPressed: () => Navigator.maybePop(context),
          ),
        ],
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            GlassCard(
              child: TextField(
                controller: _words,
                style: theme.body,
                minLines: 8,
                maxLines: null,
                autofocus: widget.note == null,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  border: InputBorder.none,
                  hintText: 'Write a note',
                  hintStyle: theme.body.copyWith(color: theme.textFaint),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
