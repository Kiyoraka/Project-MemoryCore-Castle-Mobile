import 'package:flutter/services.dart';

/// Android's own file picker.
class PhoneFiles {
  const PhoneFiles();

  static const _phone = MethodChannel('castle/files');

  /// False when the member turned back without choosing a place.
  Future<bool> save(String name, Uint8List bytes) async =>
      await _phone.invokeMethod<bool>('save', {'name': name, 'bytes': bytes}) ?? false;

  /// None when the member turned back without choosing a file.
  Future<Uint8List?> open() => _phone.invokeMethod<Uint8List>('open');
}
