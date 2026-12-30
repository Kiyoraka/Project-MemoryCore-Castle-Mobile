import 'package:material_ui/material_ui.dart';

import '../theme/castle_theme.dart';
import '../widgets/castle_page.dart';
import '../widgets/glass.dart';

/// Says what Lataif is not, before it is opened for the first time. True only when the member accepted it.
Future<bool> askToEnterLataif(BuildContext context) async =>
    await showCastleSheet<bool>(context, (_) => const _Warning()) ?? false;

class _Warning extends StatefulWidget {
  const _Warning();

  @override
  State<_Warning> createState() => _WarningState();
}

class _WarningState extends State<_Warning> {
  var _permitted = false;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final strong = theme.bodySoft.copyWith(color: theme.text, fontVariations: const [FontVariation.weight(600)]);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(Icons.nightlight_outlined, size: 32, color: theme.text),
        const SizedBox(height: 8),
        Semantics(
          header: true,
          child: Text('Before you enter', style: theme.title, textAlign: TextAlign.center),
        ),
        const SizedBox(height: 12),
        Text('Zikir of the lataif is learned from a teacher, not from an app.', style: theme.bodySoft),
        const SizedBox(height: 12),
        Text.rich(
          TextSpan(
            style: theme.bodySoft,
            children: [
              const TextSpan(text: 'Enter only with the permission of your own '),
              TextSpan(text: 'Tuan Mursyid', style: strong),
              const TextSpan(text: ', whose '),
              TextSpan(text: 'sanad', style: strong),
              const TextSpan(
                text: ' is true and unbroken. Follow what he gave you: its order, its number and its adab.',
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'This page only helps you count. It teaches nothing, gives no permission, and takes no teacher\'s place. '
          'Without that guidance you enter at your own risk.',
          style: theme.bodySoft,
        ),
        const SizedBox(height: 8),
        MergeSemantics(
          child: CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            activeColor: theme.accentEnd,
            checkColor: theme.onAccent,
            title: Text('I have permission from my Tuan Mursyid for this.', style: theme.body),
            value: _permitted,
            onChanged: (on) => setState(() => _permitted = on ?? false),
          ),
        ),
        const SizedBox(height: 12),
        AccentButton(label: 'Enter', onPressed: _permitted ? () => Navigator.pop(context, true) : null),
        const SizedBox(height: 4),
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(96, 48)),
          onPressed: () => Navigator.pop(context, false),
          child: Text('Go back', style: theme.body.copyWith(color: theme.textSoft)),
        ),
      ],
    );
  }
}
