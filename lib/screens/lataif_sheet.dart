import 'package:material_ui/material_ui.dart';

import '../data/kept.dart';
import '../data/memory_scope.dart';
import '../lataif/lataif_figure.dart';
import '../numbers.dart';
import '../theme/calm_colours.dart';
import '../theme/castle_theme.dart';
import '../widgets/castle_page.dart';
import '../widgets/glass.dart';
import '../widgets/glass_field.dart';
import '../zikir/zikir_counter.dart';

/// Gives [latifa] a colour and a number, or takes them away.
Future<void> openLatifaSheet(BuildContext context, Latifa latifa) async {
  final memory = MemoryScope.of(context);
  final changed = await showCastleSheet<Latifa>(context, (_) => _LatifaForm(latifa));
  if (changed != null) await memory.lataif.put(changed);
}

/// Asks how many were counted, to add them at once. None when it was closed.
Future<int?> askHowMany(BuildContext context) => showCastleSheet<int>(context, (_) => const _ManyForm());

class _ManyForm extends StatefulWidget {
  const _ManyForm();

  @override
  State<_ManyForm> createState() => _ManyFormState();
}

class _ManyFormState extends State<_ManyForm> {
  final _many = TextEditingController();

  @override
  void dispose() {
    _many.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final many = readNumber(_many.text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Add what you counted', style: CastleTheme.of(context).title),
        const SizedBox(height: 16),
        GlassField(
          controller: _many,
          hint: 'How many',
          autofocus: true,
          digits: true,
          maxLength: ZikirChoices.numberLength,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 20),
        AccentButton(
          label: many == null ? 'Add' : 'Add ${grouped(many)}',
          onPressed: many == null ? null : () => Navigator.pop(context, many),
        ),
      ],
    );
  }
}

class _LatifaForm extends StatefulWidget {
  const _LatifaForm(this.latifa);

  final Latifa latifa;

  @override
  State<_LatifaForm> createState() => _LatifaFormState();
}

class _LatifaFormState extends State<_LatifaForm> {
  late final _number = TextEditingController(text: widget.latifa.target?.toString());
  late int? _colour = widget.latifa.colour;

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  void _save() => Navigator.pop(
    context,
    Latifa(
      uid: widget.latifa.uid,
      id: widget.latifa.id,
      name: widget.latifa.name,
      colour: _colour,
      target: readNumber(_number.text),
      position: widget.latifa.position,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final empty = _number.text.isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.latifa.name, style: theme.title),
        const SizedBox(height: 16),
        Text('Colour', style: theme.bodySoft),
        const SizedBox(height: 4),
        Wrap(
          spacing: 4,
          runSpacing: 4,
          children: [
            for (final (name, colour) in [('None', null), for (final calm in calmColours) (calm.name, calm.color)])
              _ColourButton(
                name: name,
                colour: colour,
                selected: _colour == colour?.toARGB32(),
                onTap: () => setState(() => _colour = colour?.toARGB32()),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: GlassField(
                controller: _number,
                hint: 'My number',
                digits: true,
                maxLength: ZikirChoices.numberLength,
                onChanged: (_) => setState(() {}),
              ),
            ),
            if (!empty)
              IconButton(
                tooltip: 'Clear the number',
                icon: Icon(Icons.close_rounded, size: 20, color: theme.textSoft),
                onPressed: () => setState(_number.clear),
              ),
          ],
        ),
        const SizedBox(height: 20),
        AccentButton(label: 'Save', onPressed: empty || readNumber(_number.text) != null ? _save : null),
      ],
    );
  }
}

/// One colour to choose. The chosen one has a ring around it.
class _ColourButton extends StatelessWidget {
  const _ColourButton({required this.name, required this.colour, required this.selected, required this.onTap});

  final String name;
  final Color? colour;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    child: IconButton(
      tooltip: name,
      onPressed: onTap,
      style: IconButton.styleFrom(
        fixedSize: const Size.square(48),
        side: selected ? BorderSide(color: CastleTheme.of(context).text, width: 2) : null,
      ),
      icon: LatifaDot(colour, size: 28),
    ),
  );
}
