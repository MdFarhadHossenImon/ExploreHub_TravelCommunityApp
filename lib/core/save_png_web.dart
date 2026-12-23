import 'dart:js_interop';
import 'dart:typed_data';
import 'package:web/web.dart' as web;

/// Downloads the picture through the browser.
Future<void> savePng(Uint8List bytes, String name) async {
  final url = web.URL.createObjectURL(web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: 'image/png')));
  final a = web.HTMLAnchorElement()
    ..href = url
    ..download = '$name.png';
  web.document.body!.append(a);
  a.click();
  a.remove();
  // Give the browser time to start the download before the address is released.
  Future.delayed(const Duration(seconds: 30), () => web.URL.revokeObjectURL(url));
}
