import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../bells.dart';
import '../data/castle_memory.dart';
import '../data/kept.dart';
import '../data/memory_scope.dart';
import '../dates.dart';
import '../theme/castle_theme.dart';
import '../widgets/castle_page.dart';
import '../widgets/glass.dart';
import '../widgets/glass_field.dart';

/// Adds a reminder, or changes [reminder]. A new one starts on [day].
Future<void> openReminderSheet(BuildContext context, {Reminder? reminder, String? day}) async {
  final memory = MemoryScope.of(context);
  final keeper = BellScope.of(context);
  final answer = await showCastleSheet<_Answer>(context, (_) => _ReminderForm(reminder: reminder, day: day));
  switch (answer) {
    case null:
      return;
    case _Delete():
      if (context.mounted) deleteReminder(context, memory, reminder!);
    case _Save(reminder: final asked):
      await memory.reminders.put(asked);
      // Android is asked only once there is something to ring.
      if (asked.dueMinute != null && !(keeper.status?.allowed ?? false)) {
        await keeper.bells.ask();
        await keeper.refreshStatus();
      }
  }
}

void deleteReminder(BuildContext context, CastleMemory memory, Reminder reminder) {
  unawaited(memory.reminders.remove(reminder.uid));
  sayLine(context, 'Reminder deleted.', action: 'Undo', onAction: () => unawaited(memory.reminders.put(reminder)));
}

sealed class _Answer {}

class _Delete extends _Answer {}

class _Save extends _Answer {
  _Save(this.reminder);

  final Reminder reminder;
}

class _ReminderForm extends StatefulWidget {
  const _ReminderForm({this.reminder, this.day});

  final Reminder? reminder;
  final String? day;

  @override
  State<_ReminderForm> createState() => _ReminderFormState();
}

class _ReminderFormState extends State<_ReminderForm> {
  late final _words = TextEditingController(text: widget.reminder?.words);
  late String? _day = widget.reminder == null ? widget.day : widget.reminder!.dueDay;
  late int? _minute = widget.reminder?.dueMinute;

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  Future<void> _pickDay(DateTime now) async {
    final day = await showDatePicker(
      context: context,
      initialDate: _day == null ? now : DateTime.parse(_day!),
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 10, 12, 31),
    );
    if (day != null && mounted) setState(() => _day = dayKey(day));
  }

  Future<void> _pickTime(DateTime now) async {
    final next = now.add(const Duration(hours: 1));
    final time = await showTimePicker(
      context: context,
      initialTime: _minute == null
          ? TimeOfDay(hour: next.hour, minute: 0)
          : TimeOfDay(hour: _minute! ~/ 60, minute: _minute! % 60),
    );
    if (time == null || !mounted) return;
    setState(() {
      _minute = time.hour * 60 + time.minute;
      _day ??= dayKey(now);
    });
  }

  void _save() {
    final words = _words.text.trim();
    if (words.isEmpty) return;
    final old = widget.reminder;
    Navigator.pop(
      context,
      _Save(Reminder(uid: old?.uid, id: old?.id, words: words, dueDay: _day, dueMinute: _minute, doneAt: old?.doneAt)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final now = MemoryScope.of(context).now();
    final draft = Reminder(words: '', dueDay: _day, dueMinute: _minute);
    final past = draft.ringsAt?.isBefore(now) ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.reminder == null ? 'New reminder' : 'Reminder', style: theme.title),
        const SizedBox(height: 16),
        GlassField(
          controller: _words,
          hint: 'What should I remind you of?',
          autofocus: widget.reminder == null,
          lines: 3,
          maxLength: 500,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        GlassGroup(
          rows: [
            _PickRow(
              icon: Icons.calendar_today_outlined,
              label: 'Day',
              value: _day == null ? 'Any day' : dayWords(_day!, now),
              onTap: () => _pickDay(now),
              onClear: _day == null ? null : () => setState(() => _day = _minute = null),
            ),
            _PickRow(
              icon: Icons.schedule_rounded,
              label: 'Time',
              value: _minute == null
                  ? 'No bell'
                  : TimeOfDay(hour: _minute! ~/ 60, minute: _minute! % 60).format(context),
              onTap: () => _pickTime(now),
              onClear: _minute == null ? null : () => setState(() => _minute = null),
            ),
          ],
        ),
        if (past)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text('This time has passed, so it will not ring.', style: theme.bodySoft),
          ),
        const SizedBox(height: 20),
        AccentButton(label: 'Save', onPressed: _words.text.trim().isEmpty ? null : _save),
        if (widget.reminder != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: TextButton(
              onPressed: () => Navigator.pop(context, _Delete()),
              child: Text('Delete', style: theme.body.copyWith(color: theme.textSoft)),
            ),
          ),
      ],
    );
  }
}

class _PickRow extends StatelessWidget {
  const _PickRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
    required this.onClear,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return Row(
      children: [
        Expanded(
          child: GlassRow(icon: icon, label: label, state: value, onTap: onTap),
        ),
        if (onClear != null)
          IconButton(
            tooltip: 'Clear $label',
            icon: Icon(Icons.close_rounded, size: 20, color: theme.textSoft),
            onPressed: onClear,
          ),
      ],
    );
  }
}
