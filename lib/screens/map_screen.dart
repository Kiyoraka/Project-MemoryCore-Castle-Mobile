import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/castle_memory.dart';
import '../data/kept.dart';
import '../data/key_vault.dart';
import '../data/memory_scope.dart';
import '../links.dart';
import '../manual.dart';
import '../map/castle_map.dart';
import '../theme/castle_theme.dart';
import '../widgets/castle_page.dart';
import '../widgets/castle_tab_bar.dart';
import '../widgets/glass.dart';
import '../widgets/glass_field.dart';
import '../widgets/key_sheet.dart';
import '../widgets/screen_page.dart';
import 'manual_screen.dart';

const mapKeyAbout =
    'The map uses your own Google key, from your own Google account. Google gives free use each month, and may charge '
    'you above it.';

Future<void> openMapKeySheet(BuildContext context) =>
    openKeySheet(context, KeyName.google, about: mapKeyAbout, manualPage: Manual.googleKey);

/// The map, drawn with the member's own Google key. Without one, a card says so.
class MapScreen extends StatefulWidget {
  const MapScreen({super.key, required this.open, required this.typing, required this.makeMap});

  /// Whether this tab is the one shown. Google counts every map that is opened, so none is until then.
  final bool open;

  /// The keyboard is up, and the bar with it gone.
  final bool typing;
  final CastleMap Function() makeMap;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  var _seen = false;

  @override
  Widget build(BuildContext context) {
    _seen |= widget.open;
    final keys = MemoryScope.of(context).keys;
    return ListenableBuilder(
      listenable: keys,
      builder: (context, _) {
        if (!keys.has(KeyName.google)) return const _NoKey();
        if (!_seen) return const SizedBox.shrink();
        // A changed key is a new map.
        return _LiveMap(key: ValueKey(keys.version(KeyName.google)), typing: widget.typing, makeMap: widget.makeMap);
      },
    );
  }
}

class _NoKey extends StatelessWidget {
  const _NoKey();

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return ScreenPage(
      heading: 'Map',
      children: [
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Icon(Icons.map_outlined, size: 32, color: theme.accent),
              ),
              const SizedBox(height: 12),
              Text('Add your Google key', style: theme.title),
              const SizedBox(height: 4),
              Text('The map uses your own Google key. Everything else works without it.', style: theme.bodySoft),
              const SizedBox(height: 16),
              AccentButton(label: 'Add a key', onPressed: () => openMapKeySheet(context)),
              TextButton(
                onPressed: () => openManualPage(context, Manual.googleKey),
                child: Text('How to get a key', style: theme.body.copyWith(color: theme.accent)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LiveMap extends StatefulWidget {
  const _LiveMap({super.key, required this.typing, required this.makeMap});

  final bool typing;
  final CastleMap Function() makeMap;

  @override
  State<_LiveMap> createState() => _LiveMapState();
}

class _LiveMapState extends State<_LiveMap> {
  static const _viewChoice = 'map_view';

  /// The whole world, until the member has looked somewhere.
  static const MapView _world = (lat: 10, lng: 60, zoom: 2);

  final _search = TextEditingController();
  late CastleMap _map;
  late CastleMemory _memory;
  var _started = false;
  var _ready = false;
  var _searching = false;
  String? _problem;
  List<FoundPlace> _found = const [];
  List<Place> _kept = const [];
  final _asked = <String>{};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _memory = MemoryScope.of(context);
    if (!_started) {
      _started = true;
      _memory.places.addListener(_readKept);
      // The list is the phone's own, so it is there with no internet too.
      unawaited(_readKept());
      _begin();
    }
  }

  @override
  void dispose() {
    _memory.places.removeListener(_readKept);
    _map.dispose();
    _search.dispose();
    super.dispose();
  }

  void _begin() {
    _map = widget.makeMap()..onNews = _hear;
    unawaited(_start(_map, Localizations.localeOf(context).languageCode));
  }

  Future<void> _start(CastleMap map, String language) async {
    final key = await _memory.keys.read(KeyName.google);
    if (!mounted || map != _map) return;
    if (key == null) {
      return setState(() => _problem = 'This phone cannot open the key any more. Add it again in Settings.');
    }
    await map.start(key, _lastView(), language);
  }

  void _again() {
    _map.dispose();
    setState(() {
      _ready = false;
      _problem = null;
      _found = const [];
      _asked.clear();
      _begin();
    });
  }

  MapView _lastView() {
    final parts = _memory.preferences[_viewChoice]?.split(',').map(double.tryParse).toList();
    if (parts == null || parts.length != 3 || parts.contains(null)) return _world;
    return (lat: parts[0]!, lng: parts[1]!, zoom: parts[2]!);
  }

  void _hear(MapNews news) {
    if (!mounted) return;
    switch (news) {
      case MapReady():
        setState(() => _ready = true);
        unawaited(_readKept());
      case MapRefused():
        // Google first says why and then only that it refused; the first is the useful one.
        if (_problem == null || news.code.isNotEmpty) setState(() => _problem = news.words);
      case MapOffline():
        setState(() => _problem = 'The map needs the internet, and there is none now.');
      case MapMoved(:final view):
        unawaited(_memory.preferences.set(_viewChoice, '${view.lat},${view.lng},${view.zoom}'));
      case MapHeld(:final lat, :final lng):
        unawaited(_keep(lat: lat, lng: lng));
      case MapPinTapped(:final id):
        final found = _found.where((p) => p.id == id).firstOrNull;
        final kept = _kept.where((p) => p.uid == id).firstOrNull;
        if (found != null) unawaited(_keep(found: found, lat: found.lat, lng: found.lng));
        if (kept != null) unawaited(_openKept(kept));
      case MapLocated(:final uid, :final lat, :final lng):
        unawaited(_memory.located(uid, lat, lng));
    }
  }

  Future<void> _readKept() async {
    final kept = await _memory.places.all();
    if (!mounted) return;
    setState(() => _kept = kept);
    if (!_ready) return;
    for (final place in kept) {
      if (place.latitude == null && _asked.add(place.uid)) unawaited(_map.locate(place.uid, place.googleId!));
    }
    await _drawPins();
  }

  Future<void> _drawPins() => _map.showPins([
    for (final p in _kept)
      if (p.latitude != null) (id: p.uid, lat: p.latitude!, lng: p.longitude!, found: false),
    for (final p in _found) (id: p.id, lat: p.lat, lng: p.lng, found: true),
  ]);

  Future<void> _find(String words) async {
    if (words.trim().isEmpty || !_ready) return;
    setState(() => _searching = true);
    try {
      final found = await _map.search(words.trim());
      if (!mounted) return;
      setState(() => _found = found);
      if (found.isEmpty) return sayLine(context, 'Google found nothing by that name.');
      await _drawPins();
      await _map.goTo(found.first.lat, found.first.lng);
    } on MapSearchProblem catch (e) {
      if (mounted) sayLine(context, e.words);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  void _clearFound() {
    _search.clear();
    setState(() => _found = const []);
    unawaited(_drawPins());
  }

  Future<void> _keep({FoundPlace? found, required double lat, required double lng}) async {
    final already = found == null ? null : _kept.where((p) => p.googleId == found.id).firstOrNull;
    if (already != null) return _openKept(already);
    final name = await showCastleSheet<String>(
      context,
      (_) => _NameForm(
        title: found == null ? 'Your own pin' : found.name,
        about: found == null ? 'Give this spot a name to keep it.' : found.address,
      ),
    );
    if (name == null) return;
    await _memory.places.put(
      Place(name: name, googleId: found?.id, latitude: lat, longitude: lng, locatedAt: _memory.now()),
    );
    if (mounted && found != null) _clearFound();
  }

  Future<void> _openKept(Place place) async {
    if (_ready && place.latitude != null) unawaited(_map.goTo(place.latitude!, place.longitude!));
    final answer = await showCastleSheet<Object>(context, (_) => _KeptPlace(place: place));
    if (!mounted) return;
    switch (answer) {
      case final String name:
        await _memory.places.put(
          Place(
            uid: place.uid,
            id: place.id,
            name: name,
            googleId: place.googleId,
            latitude: place.latitude,
            longitude: place.longitude,
            locatedAt: place.locatedAt,
          ),
        );
      case false:
        await _memory.places.remove(place.uid);
        if (!mounted) return;
        sayLine(context, 'Place deleted.', action: 'Undo', onAction: () => unawaited(_memory.places.put(place)));
      case true:
        await openLink(
          googleMapsLink(
            name: place.name,
            googleId: place.googleId,
            latitude: place.latitude,
            longitude: place.longitude,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final typing = widget.typing;
    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(16, MediaQuery.viewPaddingOf(context).top + 12, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: GlassField(
                  controller: _search,
                  hint: 'Search a place',
                  icon: Icons.search_rounded,
                  onSubmitted: _find,
                ),
              ),
              if (_searching)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: SizedBox.square(
                    dimension: 24,
                    child: CircularProgressIndicator(strokeWidth: 2, color: theme.accent),
                  ),
                )
              else if (_found.isNotEmpty)
                IconButton(
                  tooltip: 'Clear the search',
                  icon: Icon(Icons.close_rounded, color: theme.textSoft),
                  onPressed: _clearFound,
                ),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(theme.cardRadius),
              child: _problem == null
                  ? Stack(
                      children: [
                        Positioned.fill(child: _map.build(context)),
                        if (!_ready) Center(child: CircularProgressIndicator(color: theme.accent)),
                      ],
                    )
                  : _Problem(words: _problem!, onAgain: _again),
            ),
          ),
        ),
        if (!typing)
          SizedBox(
            // Google's logo stands at the map's lower left and must stay readable, so the map ends above this.
            height: (MediaQuery.sizeOf(context).height * 0.19).clamp(116, 190),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: _found.isEmpty ? _keptList(theme) : _foundList(theme),
            ),
          ),
        SizedBox(height: typing ? 12 : CastleTabBar.clearance(context) - 12),
      ],
    );
  }

  Widget _foundList(CastleTheme theme) => _PlaceList(
    title: 'Found',
    rows: [
      for (final p in _found)
        _PlaceRow(
          name: p.name,
          about: p.address,
          onTap: () {
            unawaited(_map.goTo(p.lat, p.lng));
            unawaited(_keep(found: p, lat: p.lat, lng: p.lng));
          },
        ),
    ],
  );

  Widget _keptList(CastleTheme theme) => _PlaceList(
    title: 'Saved places',
    empty: 'Search for a place, or hold a finger on the map to pin your own.',
    rows: [for (final p in _kept) _PlaceRow(name: p.name, onTap: () => _openKept(p))],
  );
}

class _Problem extends StatelessWidget {
  const _Problem({required this.words, required this.onAgain});

  final String words;
  final VoidCallback onAgain;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return SizedBox.expand(
      child: GlassCard(
        child: Center(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(words, style: theme.body, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: onAgain,
                  child: Text('Try again', style: theme.body.copyWith(color: theme.accent)),
                ),
                TextButton(
                  onPressed: () => openMapKeySheet(context),
                  child: Text('Change the key', style: theme.body.copyWith(color: theme.accent)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PlaceList extends StatelessWidget {
  const _PlaceList({required this.title, this.empty, required this.rows});

  final String title;
  final String? empty;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return GlassCard(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(title, style: theme.title),
          ),
          if (rows.isEmpty && empty != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: Text(empty!, style: theme.bodySoft),
            ),
          ...rows,
        ],
      ),
    );
  }
}

class _PlaceRow extends StatelessWidget {
  const _PlaceRow({required this.name, this.about, required this.onTap});

  final String name;
  final String? about;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return TapArea(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Row(
          children: [
            Icon(Icons.place_outlined, size: 22, color: theme.text),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: theme.body),
                  if (about != null && about!.isNotEmpty) Text(about!, style: theme.bodySoft),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: theme.textSoft),
          ],
        ),
      ),
    );
  }
}

/// Asks what the member calls a place. It gives the name back, or nothing.
class _NameForm extends StatefulWidget {
  const _NameForm({required this.title, required this.about, this.name = ''});

  final String title;
  final String about;
  final String name;

  @override
  State<_NameForm> createState() => _NameFormState();
}

class _NameFormState extends State<_NameForm> {
  late final _name = TextEditingController(text: widget.name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    final name = _name.text.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.title, style: theme.title),
        const SizedBox(height: 4),
        Text(widget.about, style: theme.bodySoft),
        const SizedBox(height: 16),
        GlassField(
          controller: _name,
          hint: 'What do you call it?',
          autofocus: true,
          maxLength: 80,
          capitalize: TextCapitalization.words,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 16),
        AccentButton(label: 'Save place', onPressed: name.isEmpty ? null : () => Navigator.pop(context, name)),
      ],
    );
  }
}

/// A saved place. It gives back true to open it in Google Maps, false to delete it, or its new name.
class _KeptPlace extends StatelessWidget {
  const _KeptPlace({required this.place});

  final Place place;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(place.name, style: theme.title),
        const SizedBox(height: 16),
        AccentButton(label: 'Open in Google Maps', onPressed: () => Navigator.pop(context, true)),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () async {
            final name = await showCastleSheet<String>(
              context,
              (_) => _NameForm(title: 'Rename', about: 'Your own name for this place.', name: place.name),
            );
            if (name != null && context.mounted) Navigator.pop(context, name);
          },
          child: Text('Rename', style: theme.body.copyWith(color: theme.accent)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text('Delete', style: theme.body.copyWith(color: theme.textSoft)),
        ),
      ],
    );
  }
}
