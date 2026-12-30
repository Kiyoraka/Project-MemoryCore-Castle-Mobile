import 'package:material_ui/material_ui.dart';

import '../brain/brain.dart';
import '../brain/chosen_brain.dart';
import '../brain/consent.dart';
import '../data/memory_scope.dart';
import '../theme/castle_theme.dart';
import '../widgets/castle_page.dart';
import '../widgets/glass.dart';

/// Shows what goes to the chosen brain, and asks, unless the member agreed before. Only a tap on Agree is a yes; going
/// back is none. With no brain chosen there is nobody to send to, and nothing to ask.
Future<bool> askToAgree(BuildContext context) async {
  final memory = MemoryScope.of(context);
  final consent = Consent(memory.preferences);
  final maker = ChosenBrain(memory).maker;
  if (maker == null || consent.given(maker)) return true;
  final agreed = await Navigator.push(context, MaterialPageRoute<bool>(builder: (_) => WhatGoesScreen(maker: maker)));
  if (agreed ?? false) {
    await consent.give(maker);
    return true;
  }
  if (context.mounted) sayLine(context, 'Nothing was sent. What you wrote is still here.');
  return false;
}

/// All that leaves this phone for [maker], before any of it does.
class WhatGoesScreen extends StatelessWidget {
  const WhatGoesScreen({super.key, required this.maker});

  final BrainMaker maker;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final memory = MemoryScope.of(context);
    final name = memory.companion.value?.name ?? 'Your companion';
    return CastlePage(
      title: 'What goes to the AI',
      body: ListenableBuilder(
        listenable: memory.preferences,
        builder: (context, _) {
          final diary = Consent(memory.preferences).diary;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              Text(
                '$name thinks with the AI of ${maker.label}, on your own account. This goes there from your phone:',
                style: theme.body,
              ),
              const SizedBox(height: 12),
              GlassGroup(
                title: 'With each message',
                rows: [
                  const GlassRow(
                    icon: Icons.chat_bubble_outline_rounded,
                    label: 'The newest part of your talk, the date and the time of day',
                  ),
                  GlassRow(
                    icon: Icons.person_outline_rounded,
                    label: '$name\'s name and character, and the name it calls you by',
                  ),
                  if (diary) const GlassRow(icon: Icons.menu_book_outlined, label: 'Your three newest diary pages'),
                  const GlassRow(icon: Icons.event_available_outlined, label: 'Your open reminders, with their days'),
                ],
              ),
              const SizedBox(height: 12),
              GlassGroup(
                title: 'When you save the diary',
                rows: [
                  const GlassRow(
                    icon: Icons.forum_outlined,
                    label: 'The talk of that day, with the same names and character',
                  ),
                  if (diary)
                    const GlassRow(icon: Icons.auto_stories_outlined, label: 'The page already written that day'),
                ],
              ),
              const SizedBox(height: 12),
              const GlassGroup(rows: [DiarySwitch()]),
              const SizedBox(height: 12),
              Text(
                'Never sent: your notes, places, zikir, qadha and lataif. Your keys stay locked, and each is shown '
                'only to the service it belongs to.',
                style: theme.bodySoft,
              ),
              const SizedBox(height: 16),
              // Side by side, so the way out is never below the edge while Agree is seen.
              Row(
                children: [
                  TextButton(
                    style: TextButton.styleFrom(minimumSize: const Size(96, 48)),
                    onPressed: () => Navigator.pop(context, false),
                    child: Text('Not now', style: theme.body),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AccentButton(label: 'Agree', onPressed: () => Navigator.pop(context, true)),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Whether pages of the diary may go to the brain.
class DiarySwitch extends StatelessWidget {
  const DiarySwitch({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final preferences = MemoryScope.of(context).preferences;
    final consent = Consent(preferences);
    return ListenableBuilder(
      listenable: preferences,
      builder: (context, _) => MergeSemantics(
        child: SwitchListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 20),
          title: Text('She may read my diary', style: theme.body),
          subtitle: Text('Off: no page of it is sent.', style: theme.bodySoft),
          value: consent.diary,
          onChanged: consent.setDiary,
        ),
      ),
    );
  }
}
