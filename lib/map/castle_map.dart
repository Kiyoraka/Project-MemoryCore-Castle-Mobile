import 'package:flutter/widgets.dart';

typedef MapView = ({double lat, double lng, double zoom});

/// One place Google found. Its name and address are shown and then forgotten; only the id may be kept.
typedef FoundPlace = ({String id, String name, String address, double lat, double lng});

typedef MapPin = ({String id, double lat, double lng, bool found});

/// What the map tells the screen.
sealed class MapNews {
  const MapNews();
}

class MapReady extends MapNews {
  const MapReady();
}

/// Google did not take the key. [code] is Google's own name for the reason, when it gave one.
class MapRefused extends MapNews {
  const MapRefused(this.code);

  final String code;

  /// The reason in words a member can act on.
  String get words => switch (code) {
    'BillingNotEnabledMapError' => 'Google asks for billing to be switched on for this key.',
    'ApiNotActivatedMapError' ||
    'ApiTargetBlockedMapError' => 'This key may not use the map yet. Switch on "Maps JavaScript API" for it.',
    'RefererNotAllowedMapError' => 'This key is limited to other websites, so the map cannot use it.',
    'OverQuotaMapError' => 'The key has reached its limit for today.',
    'ExpiredKeyMapError' => 'This key has expired.',
    _ => 'Google did not accept this key.',
  };
}

class MapOffline extends MapNews {
  const MapOffline();
}

class MapMoved extends MapNews {
  const MapMoved(this.view);

  final MapView view;
}

/// A finger held on the map: the member's own pin.
class MapHeld extends MapNews {
  const MapHeld(this.lat, this.lng);

  final double lat;
  final double lng;
}

class MapPinTapped extends MapNews {
  const MapPinTapped(this.id);

  final String id;
}

class MapLocated extends MapNews {
  const MapLocated(this.uid, this.lat, this.lng);

  final String uid;
  final double lat;
  final double lng;
}

/// The search did not work, in words for the member.
class MapSearchProblem implements Exception {
  const MapSearchProblem(this.words);

  final String words;
}

/// A map on the screen. The real one is Google's web map; a test brings its own.
abstract class CastleMap {
  /// Every piece of news goes here.
  late void Function(MapNews news) onNews;

  Future<void> start(String key, MapView view, String language);
  Future<List<FoundPlace>> search(String words);

  /// Asks Google again where a kept place is; the answer comes as [MapLocated].
  Future<void> locate(String uid, String googleId);
  Future<void> showPins(List<MapPin> pins);
  Future<void> goTo(double lat, double lng);
  Widget build(BuildContext context);
  void dispose();
}
