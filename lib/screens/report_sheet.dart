import 'package:material_ui/material_ui.dart';

import '../data/kept.dart';
import '../reports.dart';
import '../theme/castle_theme.dart';
import '../version.dart';
import '../widgets/castle_page.dart';
import '../widgets/glass.dart';
import '../widgets/glass_field.dart';

/// Reports one answer of the companion's.
Future<void> openAnswerReport(BuildContext context, String words) => _open(context, words);

/// Tells the maker of the app what went wrong with it.
Future<void> openProblemReport(BuildContext context) => _open(context, null);

Future<void> _open(BuildContext context, String? answer) async {
  final carrier = ReportScope.of(context);
  final report = await showCastleSheet<Report>(context, (_) => _ReportForm(answer: answer));
  if (report == null) return;
  final end = await carrier.send(report);
  if (context.mounted) {
    sayLine(context, switch (end) {
      ReportEnd.sent => 'Sent. Thank you.',
      ReportEnd.waits => 'It is kept on this phone, and goes when it can.',
      ReportEnd.refused => 'It could not be taken. An update of the app may help.',
    });
  }
}

class _ReportForm extends StatefulWidget {
  const _ReportForm({required this.answer});

  final String? answer;

  @override
  State<_ReportForm> createState() => _ReportFormState();
}

class _ReportFormState extends State<_ReportForm> {
  final _own = TextEditingController();
  String? _reason;

  /// One number for the whole form, so the one shown is the one sent.
  final _uid = newUid();

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  Report? get _report => switch (widget.answer) {
    null => _own.text.trim().isEmpty ? null : Report(uid: _uid, answer: false, words: _own.text.trim()),
    final answer => _reason == null ? null : Report(uid: _uid, answer: true, reason: _reason!, words: answer),
  };

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final report = _report;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.answer == null ? 'Report a problem' : 'Report this answer', style: theme.title),
        const SizedBox(height: 4),
        Text(
          'It goes to the one who makes this app. Read it first: only the words you see below are sent, so look for a '
          'name or anything private in them.',
          style: theme.bodySoft,
        ),
        const SizedBox(height: 16),
        if (widget.answer == null)
          GlassField(
            controller: _own,
            hint: 'What went wrong?',
            lines: 8,
            maxLength: Report.longest,
            autofocus: true,
            onChanged: (_) => setState(() {}),
          )
        else
          GlassGroup(
            rows: [
              for (final reason in reportReasons)
                GlassRow(
                  icon: reason == _reason ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                  label: reason,
                  onTap: () => setState(() => _reason = reason),
                ),
            ],
          ),
        if (report != null) ...[
          const SizedBox(height: 16),
          Text('This is all that is sent:', style: theme.bodySoft),
          const SizedBox(height: 8),
          GlassCard(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 180),
              child: SingleChildScrollView(
                child: Text(
                  [
                    if (report.reason.isNotEmpty) report.reason,
                    report.words,
                    'App version $appVersion',
                    'Report number ${report.uid}',
                  ].join('\n\n'),
                  style: theme.body,
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 20),
        AccentButton(label: 'Send', onPressed: report == null ? null : () => Navigator.pop(context, report)),
      ],
    );
  }
}
