import 'package:flutter/services.dart';

const _phone = MethodChannel('castle/tremble');

/// The phone trembles once, long enough to be felt with closed eyes.
Future<void> tremble() => _phone.invokeMethod('once');
