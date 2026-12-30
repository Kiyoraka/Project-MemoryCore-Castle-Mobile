import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/kept.dart';
import '../data/memory_scope.dart';
import '../dates.dart';
import '../theme/castle_theme.dart';
import '../widgets/glass.dart';
import 'note_editor.dart';
import 'reminder_sheet.dart';

/// A reminder: a circle to tick, its words, and when. A tap on the words changes it.
class ReminderRow extends StatelessWidget {
  const ReminderRow({super.key, required this.reminder, required this.now, this.showDay = false});

  final Reminder reminder;
  final DateTime now;
  final bool showDay;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final memory = MemoryScope.of(context);
    final late = !reminder.done && reminder.dueDay != null && reminder.dueDay!.compareTo(dayKey(now)) < 0;
    final when = [
      if (reminder.dueDay != null && (showDay || late)) dayWords(reminder.dueDay!, now),
      if (reminder.dueMinute case final minute?) TimeOfDay(hour: minute ~/ 60, minute: minute % 60).format(context),
    ].join(', ');
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 8, top: 4),
          child: Semantics(
            label: reminder.words,
            child: Checkbox(
              value: reminder.done,
              shape: const CircleBorder(),
              activeColor: theme.accentEnd,
              checkColor: theme.onAccent,
              side: BorderSide(color: theme.textSoft, width: 1.6),
              onChanged: (on) => unawaited(memory.reminders.put(reminder.ticked(on! ? memory.now() : null))),
            ),
          ),
        ),
        Expanded(
          child: TapArea(
            onTap: () => openReminderSheet(context, reminder: reminder),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 14, 20, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    reminder.words,
                    style: reminder.done
                        ? theme.body.copyWith(color: theme.textFaint, decoration: TextDecoration.lineThrough)
                        : theme.body,
                  ),
                  if (when.isNotEmpty)
                    Text(when, style: theme.bodySoft.copyWith(color: late ? theme.accent : theme.textSoft)),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class NoteRow extends StatelessWidget {
  const NoteRow({super.key, required this.note});

  final Note note;

  @override
  Widget build(BuildContext context) => TapArea(
    onTap: () => openNoteEditor(context, note: note),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Text(note.words, style: CastleTheme.of(context).body, maxLines: 3, overflow: TextOverflow.ellipsis),
    ),
  );
}

class EmptyLine extends StatelessWidget {
  const EmptyLine(this.words, {super.key});

  final String words;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
    child: Text(words, style: CastleTheme.of(context).bodySoft),
  );
}
