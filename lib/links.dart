import 'package:flutter/services.dart';

const _phone = MethodChannel('castle/links');

/// Opens a web address outside the app. False when the phone has nothing to open it with.
Future<bool> openLink(Uri url) async => await _phone.invokeMethod<bool>('open', {'url': '$url'}) ?? false;

/// A place in the Google Maps app, or in the browser when the app is not there.
Uri googleMapsLink({required String name, String? googleId, double? latitude, double? longitude}) =>
    Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': latitude != null && longitude != null ? '$latitude,$longitude' : name,
      'query_place_id': ?googleId,
    });
