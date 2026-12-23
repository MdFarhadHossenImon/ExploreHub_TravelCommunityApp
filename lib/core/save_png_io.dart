import 'dart:typed_data';
import 'package:gal/gal.dart';

/// Saves the picture to the phone's gallery.
Future<void> savePng(Uint8List bytes, String name) async {
  if (!await Gal.hasAccess()) await Gal.requestAccess();
  await Gal.putImageBytes(bytes, name: name);
}
