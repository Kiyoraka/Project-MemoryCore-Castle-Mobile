import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/castle_memory.dart';
import '../data/kept.dart';
import '../data/memory_scope.dart';
import '../theme/castle_theme.dart';
import '../widgets/castle_page.dart';
import '../widgets/glass.dart';
import '../widgets/glass_field.dart';
import '../zikir/the_five.dart';
import '../zikir/zikir_counter.dart';
import '../zikir/zikir_looks.dart';

/// Adds one of the member's own, or changes [zikir]. The words of the five stay as they are.
Future<void> openZikirSheet(BuildContext context, {Zikir? zikir}) async {
  final memory = MemoryScope.of(context);
  final answer = await showCastleSheet<_Answer>(context, (_) => _ZikirForm(zikir: zikir));
  switch (answer) {
    case null:
      return;
    case _Remove():
      if (context.mounted) _remove(context, memory, zikir!);
    case _Save(zikir: final asked):
      await memory.zikir.put(asked);
  }
}

void _remove(BuildContext context, CastleMemory memory, Zikir zikir) {
  unawaited(memory.zikir.remove(zikir.uid));
  sayLine(
    context,
    'Removed. What you counted stays in Overall.',
    action: 'Undo',
    onAction: () => unawaited(memory.zikir.put(zikir)),
  );
}

sealed class _Answer {}

class _Remove extends _Answer {}

class _Save extends _Answer {
  _Save(this.zikir);

  final Zikir zikir;
}

class _ZikirForm extends StatefulWidget {
  const _ZikirForm({this.zikir});

  final Zikir? zikir;

  @override
  State<_ZikirForm> createState() => _ZikirFormState();
}

class _ZikirFormState extends State<_ZikirForm> {
  late final _name = TextEditingController(text: widget.zikir?.name);
  late final _meaning = TextEditingController(text: widget.zikir?.meaning);
  late final _arabic = TextEditingController(text: widget.zikir?.arabic);
  late final _number = TextEditingController(text: widget.zikir?.target?.toString());
  late var _sayyidina = widget.zikir?.arabic == TheFive.sayyidina.arabic;

  bool get _ofTheFive => TheFive.uids.contains(widget.zikir?.uid);

  @override
  void dispose() {
    for (final field in [_name, _meaning, _arabic, _number]) {
      field.dispose();
    }
    super.dispose();
  }

  bool get _whole => _name.text.trim().isNotEmpty && (_number.text.isEmpty || readNumber(_number.text) != null);

  Future<void> _save() async {
    final old = widget.zikir;
    final form = _sayyidina ? TheFive.sayyidina : TheFive.plain;
    final isSelawat = old?.uid == TheFive.selawat;
    final position = old?.position ?? await _last() + 1;
    if (!mounted) return;
    Navigator.pop(
      context,
      _Save(
        Zikir(
          uid: old?.uid,
          id: old?.id,
          name: _name.text.trim(),
          meaning: isSelawat ? form.meaning : _meaning.text.trim(),
          arabic: isSelawat ? form.arabic : _arabic.text.trim(),
          target: readNumber(_number.text),
          position: position,
        ),
      ),
    );
  }

  Future<int> _last() async => (await MemoryScope.of(context).zikir.all()).lastOrNull?.position ?? 0;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final forAll = ZikirChoices(MemoryScope.of(context).preferences).number;
    void changed(String _) => setState(() {});
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.zikir == null ? 'My own zikir' : widget.zikir!.name, style: theme.title),
        const SizedBox(height: 16),
        if (_ofTheFive)
          ArabicWords(
            widget.zikir!.uid != TheFive.selawat
                ? widget.zikir!.arabic
                : _sayyidina
                ? TheFive.sayyidina.arabic
                : TheFive.plain.arabic,
            size: 28,
          )
        else ...[
          GlassField(controller: _name, hint: 'Name', maxLength: 60, onChanged: changed),
          const SizedBox(height: 12),
          GlassField(
            controller: _arabic,
            hint: 'Arabic, if you like',
            lines: 4,
            maxLength: 500,
            capitalize: TextCapitalization.none,
            arabic: true,
          ),
          const SizedBox(height: 12),
          GlassField(controller: _meaning, hint: 'Meaning, if you like', lines: 3, maxLength: 200),
        ],
        if (widget.zikir?.uid == TheFive.selawat)
          MergeSemantics(
            child: SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              title: Text('With "sayyidina"', style: theme.body),
              value: _sayyidina,
              onChanged: (on) => setState(() => _sayyidina = on),
            ),
          ),
        const SizedBox(height: 12),
        GlassField(
          controller: _number,
          hint: 'Its own number (now $forAll, as for all)',
          digits: true,
          maxLength: ZikirChoices.numberLength,
          onChanged: changed,
        ),
        const SizedBox(height: 20),
        AccentButton(label: 'Save', onPressed: _whole ? _save : null),
        if (widget.zikir != null && !_ofTheFive)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: TextButton(
              onPressed: () => Navigator.pop(context, _Remove()),
              child: Text('Remove', style: theme.body.copyWith(color: theme.textSoft)),
            ),
          ),
      ],
    );
  }
}

/// Asks for the member's own number for a round. None when it was closed.
Future<int?> askNumber(BuildContext context, int now) => showCastleSheet<int>(context, (_) => _NumberForm(now));

class _NumberForm extends StatefulWidget {
  const _NumberForm(this.now);

  final int now;

  @override
  State<_NumberForm> createState() => _NumberFormState();
}

class _NumberFormState extends State<_NumberForm> {
  late final _number = TextEditingController(text: '${widget.now}');

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final number = readNumber(_number.text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('My number', style: CastleTheme.of(context).title),
        const SizedBox(height: 16),
        GlassField(
          controller: _number,
          hint: 'How many in a round',
          autofocus: true,
          digits: true,
          maxLength: ZikirChoices.numberLength,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 20),
        AccentButton(label: 'Save', onPressed: number == null ? null : () => Navigator.pop(context, number)),
      ],
    );
  }
}
