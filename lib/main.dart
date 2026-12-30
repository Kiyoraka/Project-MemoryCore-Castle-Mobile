import 'dart:io' show HttpClient;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_lock.dart';
import 'bells.dart';
import 'brain/brain.dart';
import 'brain/chosen_brain.dart';
import 'brain/talk.dart';
import 'data/castle_memory.dart';
import 'data/kept.dart';
import 'data/memory_scope.dart';
import 'map/castle_map.dart';
import 'map/google_web_map.dart';
import 'reports.dart';
import 'screens/first_opening.dart';
import 'shell.dart';
import 'theme/aurora_glass.dart';
import 'theme/castle_theme.dart';
import 'voice/eleven_labs.dart';
import 'voice/her_voice.dart';
import 'widgets/castle_page.dart';
import 'widgets/castle_tab_bar.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  runApp(CastleApp(memory: await CastleMemory.open()));
}

class CastleApp extends StatefulWidget {
  const CastleApp({
    super.key,
    required this.memory,
    this.theme = auroraGlass,
    this.bells = const Bells(),
    this.makeMap = GoogleWebMap.new,
    this.brainOf = Brain.of,
    this.reportConnect,
    this.voiceOf = HerVoice.new,
    this.guard = const PhoneGuard(),
  });

  final CastleMemory memory;

  /// The one look every screen reads from.
  final CastleTheme theme;
  final Bells bells;
  final CastleMap Function() makeMap;
  final Brain Function(BrainMaker maker) brainOf;

  /// The way to the one who makes the app; a test brings its own.
  final HttpClient Function()? reportConnect;
  final HerVoice Function(CastleMemory memory) voiceOf;
  final PhoneGuard guard;

  @override
  State<CastleApp> createState() => _CastleAppState();
}

class _CastleAppState extends State<CastleApp> {
  final _tab = ValueNotifier(CastleTab.home);
  final _navigator = GlobalKey<NavigatorState>();
  late final _keeper = BellKeeper(widget.memory, bells: widget.bells, onOpened: _openToday)..start();

  late final _reports = ReportCarrier(widget.memory, connect: widget.reportConnect)..start();
  late final _lock = AppLock(widget.memory, guard: widget.guard)..start();
  late final _voice = widget.voiceOf(widget.memory);
  late final _talk = Talk(widget.memory, widget.brainOf, onAnswered: _speakAloud);

  /// Reads an answer aloud when the member switched it on and has the app open.
  Future<void> _speakAloud(ChatLine line) async {
    final open = WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed;
    if (!_voice.ready || !_voice.aloud || open != AppLifecycleState.resumed) return;
    if (line.words.length > HerVoice.longAnswer) return;
    try {
      await _voice.speak(line.uid, line.words);
    } on VoiceProblem catch (e) {
      final here = _navigator.currentContext;
      if (here != null && here.mounted) sayLine(here, e.words);
    }
  }

  /// A tapped reminder leads to Today, whatever was open.
  void _openToday() {
    _navigator.currentState?.popUntil((route) => route.isFirst);
    _tab.value = CastleTab.today;
  }

  @override
  void dispose() {
    _keeper.dispose();
    _talk.dispose();
    _voice.dispose();
    _reports.dispose();
    _lock.dispose();
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CastleThemeScope(
    theme: widget.theme,
    child: MemoryScope(
      memory: widget.memory,
      child: AppLockScope(
        lock: _lock,
        child: BrainScope(
          brainOf: widget.brainOf,
          child: ReportScope(
            carrier: _reports,
            child: VoiceScope(
              voice: _voice,
              child: TalkScope(
                talk: _talk,
                child: BellScope(
                  keeper: _keeper,
                  child: MaterialApp(
                    title: 'MemoryCore Castle',
                    debugShowCheckedModeBanner: false,
                    restorationScopeId: 'castle',
                    navigatorKey: _navigator,
                    builder: (context, child) => LockedDoor(child: child!),
                    theme: widget.theme.toMaterial(),
                    home: ListenableBuilder(
                      listenable: widget.memory.companion,
                      builder: (context, _) => widget.memory.companion.value == null
                          ? const FirstOpening()
                          : CastleShell(tab: _tab, makeMap: widget.makeMap),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
