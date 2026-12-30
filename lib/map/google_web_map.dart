import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../links.dart';
import 'castle_map.dart';

/// Google's web map in a page of our own. The Android map takes its key only when the app is built; the web map takes
/// the one the member typed.
class GoogleWebMap extends CastleMap {
  /// The page's own address. Android keeps this name for pages that live inside an app, so it is always the same and a
  /// member can limit the key to it: `https://appassets.androidplatform.net/*`.
  static const address = 'https://appassets.androidplatform.net';

  static const _searchWait = Duration(seconds: 20);

  late final WebViewController _page = WebViewController()
    ..setJavaScriptMode(JavaScriptMode.unrestricted)
    ..setBackgroundColor(const Color(0x00000000));

  /// The key is in the addresses Google's page loads, so what the web view kept of them goes when the app is left. With
  /// it go the cookies and what the page stored: this is the only web view of the app, so all of them are Google's.
  late final _life = AppLifecycleListener(onHide: _forget);
  final _loaded = Completer<void>();
  final _searches = <int, Completer<List<FoundPlace>>>{};
  var _turn = 0;
  var _gone = false;

  @override
  Future<void> start(String key, MapView view, String language) async {
    final html = await rootBundle.loadString('assets/map/map.html');
    if (_gone) return;
    _life;
    await _page.addJavaScriptChannel('Castle', onMessageReceived: (m) => _hear(m.message));
    await _page.setNavigationDelegate(
      NavigationDelegate(
        onPageFinished: (_) {
          if (!_loaded.isCompleted) _loaded.complete();
        },
        // The page never leaves itself: Google's own links open outside.
        onNavigationRequest: (request) {
          if (request.url.startsWith(address) || !request.isMainFrame) return NavigationDecision.navigate;
          unawaited(openLink(Uri.parse(request.url)));
          return NavigationDecision.prevent;
        },
      ),
    );
    await _page.loadHtmlString(html, baseUrl: '$address/map.html');
    await _loaded.future;
    await _run('start', [
      key,
      {'lat': view.lat, 'lng': view.lng, 'zoom': view.zoom},
      language,
    ]);
  }

  Future<void> _run(String what, List<Object?> args) async {
    if (_gone) return;
    await _page.runJavaScript('$what(${args.map(jsonEncode).join(', ')});');
  }

  void _hear(String line) {
    if (_gone) return;
    final news = jsonDecode(line) as Map<String, dynamic>;
    double number(String name) => (news[name] as num).toDouble();
    switch (news['type']) {
      case 'ready':
        onNews(const MapReady());
      case 'refused':
        onNews(MapRefused(news['code'] as String));
      case 'offline' || 'broken':
        onNews(const MapOffline());
      case 'view':
        onNews(MapMoved((lat: number('lat'), lng: number('lng'), zoom: number('zoom'))));
      case 'held':
        onNews(MapHeld(number('lat'), number('lng')));
      case 'pin':
        onNews(MapPinTapped(news['id'] as String));
      case 'located':
        onNews(MapLocated(news['uid'] as String, number('lat'), number('lng')));
      case 'found':
        _searches.remove(news['turn'])?.complete([
          for (final p in (news['places'] as List).cast<Map<String, dynamic>>())
            (
              id: p['id'] as String,
              name: p['name'] as String,
              address: p['address'] as String,
              lat: (p['lat'] as num).toDouble(),
              lng: (p['lng'] as num).toDouble(),
            ),
        ]);
      case 'notFound':
        final words = news['words'] as String;
        _searches
            .remove(news['turn'])
            ?.completeError(
              MapSearchProblem(
                words.contains(RegExp('not been used|disabled|blocked|PERMISSION_DENIED|not authorized|not activated'))
                    ? 'This key may not search yet. Switch on "Places API (New)" for it.'
                    : 'The search did not work. Try again in a moment.',
              ),
            );
    }
  }

  @override
  Future<List<FoundPlace>> search(String words) async {
    final turn = ++_turn;
    final answer = _searches[turn] = Completer();
    await _run('search', [turn, words]);
    return answer.future.timeout(
      _searchWait,
      onTimeout: () {
        _searches.remove(turn);
        throw const MapSearchProblem('Google did not answer. Is there internet?');
      },
    );
  }

  @override
  Future<void> locate(String uid, String googleId) => _run('locate', [uid, googleId]);

  @override
  Future<void> showPins(List<MapPin> pins) => _run('showPins', [
    [
      for (final p in pins) {'id': p.id, 'lat': p.lat, 'lng': p.lng, 'kind': p.found ? 'found' : 'kept'},
    ],
  ]);

  @override
  Future<void> goTo(double lat, double lng) => _run('goTo', [lat, lng]);

  @override
  Widget build(BuildContext context) => WebViewWidget(controller: _page);

  void _forget() {
    unawaited(_page.clearCache());
    unawaited(_page.clearLocalStorage());
    unawaited(WebViewCookieManager().clearCookies());
  }

  @override
  void dispose() {
    _gone = true;
    _life.dispose();
    _forget();
  }
}
