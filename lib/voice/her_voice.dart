import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../data/castle_memory.dart';
import '../data/key_vault.dart';
import 'eleven_labs.dart';

/// The phone's own player.
class PhonePlayer {
  const PhonePlayer();

  static const _phone = MethodChannel('castle/player');

  Future<Directory> folder() async => Directory((await _phone.invokeMethod<String>('folder'))!);

  /// Plays a file or an https address to its end. False when it was stopped before.
  Future<bool> play(String source) async => await _phone.invokeMethod<bool>('play', {'source': source}) ?? false;

  Future<void> stop() => _phone.invokeMethod('stop');
}

/// She reads her answers aloud. Each spoken line stays on the phone for a while, so the same words are paid for once.
class HerVoice extends ChangeNotifier {
  HerVoice(this.memory, {ElevenLabs? service, this.player = const PhonePlayer()}) : service = service ?? ElevenLabs();

  static const _voice = 'voice_id';
  static const _voiceName = 'voice_name';
  static const _aloud = 'speak_answers';

  /// The most clips kept; the oldest go first.
  static const mostClips = 60;

  /// An answer longer than this is asked about first, and is not read aloud by itself.
  static const longAnswer = 1000;

  /// A long answer is made in parts, so the first is heard while the next is made.
  static const part = 1500;

  final CastleMemory memory;
  final ElevenLabs service;
  final PhonePlayer player;

  var _turn = 0;
  String? _speaking;

  /// The one being spoken, or made ready, now.
  String? get speaking => _speaking;

  bool get ready => memory.keys.has(KeyName.elevenlabs) && memory.preferences[_voice] != null;
  String? get voiceId => memory.preferences[_voice];
  String? get voiceName => memory.preferences[_voiceName];
  bool get aloud => memory.preferences[_aloud] == 'yes';

  Future<void> choose(VoiceChoice voice) async {
    await memory.preferences.set(_voice, voice.id);
    await memory.preferences.set(_voiceName, voice.name);
    notifyListeners();
  }

  Future<void> setAloud(bool on) async {
    await memory.preferences.set(_aloud, on ? 'yes' : null);
    notifyListeners();
  }

  Future<String> _key() async {
    final key = await memory.keys.read(KeyName.elevenlabs);
    if (key == null) throw const VoiceProblem('Add your ElevenLabs key again: this phone cannot open it.');
    return key;
  }

  Future<List<VoiceChoice>> voices() async => service.voices(await _key());

  Future<({int left, int of})> credit() async => service.credit(await _key());

  /// Speaks [words]; [name] tells its clips from others. It throws a [VoiceProblem] when it cannot.
  Future<void> speak(String name, String words) async {
    await stop();
    final turn = ++_turn;
    _tell(name);
    try {
      final voice = voiceId;
      if (voice == null) throw const VoiceProblem('Choose a voice first, in Settings, Her voice.');
      final parts = partsOf(words);
      Future<File>? next = _clip(name, voice, 0, parts);
      for (var i = 0; next != null; i++) {
        final clip = await next;
        if (turn != _turn) return;
        next = i + 1 < parts.length ? _clip(name, voice, i + 1, parts) : null;
        // Its fault, if it has one, is met when its turn comes.
        unawaited(next?.then<void>((_) {}, onError: (_) {}));
        final whole = await player.play(clip.path);
        if (!whole || turn != _turn) return;
      }
    } on PlatformException {
      throw const VoiceProblem('This phone could not play it.');
    } finally {
      if (turn == _turn) _tell(null);
    }
  }

  /// Plays a voice's own sample, which costs nothing.
  Future<void> sample(VoiceChoice voice) async {
    await stop();
    if (voice.sample == null) return;
    final turn = ++_turn;
    _tell(voice.id);
    try {
      await player.play(voice.sample!);
    } on PlatformException {
      throw const VoiceProblem('This sample could not be played.');
    } finally {
      if (turn == _turn) _tell(null);
    }
  }

  Future<void> stop() async {
    if (_speaking == null) return;
    _turn++;
    _tell(null);
    await player.stop();
  }

  /// Forgets the clips of a line that was deleted.
  Future<void> forget(String name) async {
    for (final clip in await _clips()) {
      if (clip.uri.pathSegments.last.startsWith('${_safe(name)}_')) await clip.delete();
    }
  }

  Future<File> _clip(String name, String voice, int i, List<String> parts) async {
    final folder = await player.folder();
    final file = File('${folder.path}/${_safe(name)}_${_safe(voice)}_$i.mp3');
    if (await file.exists()) return file;
    final Uint8List sound = await service.speak(await _key(), voice, parts[i]);
    if (sound.isEmpty) throw const VoiceProblem('ElevenLabs sent back an empty sound.');
    // Written beside and then renamed, so half a clip is never taken for a whole one.
    final half = File('${file.path}.half');
    await half.writeAsBytes(sound, flush: true);
    await half.rename(file.path);
    await _tidy();
    return file;
  }

  Future<List<File>> _clips() async {
    final folder = await player.folder();
    if (!await folder.exists()) return const [];
    return [
      for (final f in await folder.list().toList())
        if (f is File) f,
    ];
  }

  Future<void> _tidy() async {
    final clips = await _clips();
    if (clips.length <= mostClips) return;
    final dated = [for (final c in clips) (c, (await c.stat()).modified)]..sort((a, b) => b.$2.compareTo(a.$2));
    for (final (clip, _) in dated.skip(mostClips)) {
      await clip.delete();
    }
  }

  static String _safe(String name) => name.replaceAll(RegExp('[^A-Za-z0-9-]'), '-');

  void _tell(String? speaking) {
    _speaking = speaking;
    if (!_gone) notifyListeners();
  }

  var _gone = false;

  @override
  void dispose() {
    unawaited(stop());
    _gone = true;
    super.dispose();
  }

  /// Cuts long words into parts at the end of a sentence, or at a space, never inside a word when there is a choice.
  static List<String> partsOf(String words) {
    final parts = <String>[];
    var rest = words.trim();
    while (rest.length > part) {
      final piece = rest.substring(0, part);
      var end = piece.lastIndexOf(RegExp(r'[.!?。！？\n]')) + 1;
      if (end < part ~/ 3) end = piece.lastIndexOf(' ') + 1;
      if (end < part ~/ 3) end = part;
      // Two halves of one sign (an emoji) stay together.
      if (end < rest.length && (rest.codeUnitAt(end) & 0xFC00) == 0xDC00) end--;
      parts.add(rest.substring(0, end).trim());
      rest = rest.substring(end).trim();
    }
    if (rest.isNotEmpty) parts.add(rest);
    return parts;
  }
}

/// Hands her voice down the tree.
class VoiceScope extends InheritedNotifier<HerVoice> {
  const VoiceScope({super.key, required HerVoice voice, required super.child}) : super(notifier: voice);

  static HerVoice of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<VoiceScope>()!.notifier!;
}
