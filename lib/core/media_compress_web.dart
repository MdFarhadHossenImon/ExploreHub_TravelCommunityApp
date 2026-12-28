import 'dart:async';
import 'dart:js_interop';

import 'package:image_picker/image_picker.dart' show XFile;
import 'package:video_player/video_player.dart';
import 'package:web/web.dart' as web;

import 'media_compress.dart';

extension type _Compressor(JSObject _) implements JSObject {
  external JSPromise<web.Blob?> compress(web.Blob file, int maxBytes, JSFunction onProgress);
  external JSPromise<web.Blob?> poster(web.Blob file);
  external void cancel();
}

Future<_Compressor>? _module;
int _job = 0;

// The picked files themselves, by blob: address. Reading them back through the address would copy hundreds of MB.
final _files = <String, web.Blob>{};

XFile _keep(web.Blob blob, String name) {
  final url = web.URL.createObjectURL(blob);
  _files[url] = blob;
  return XFile(url, name: name, length: blob.size, mimeType: blob.type);
}

Future<XFile?> pickVideo() {
  final done = Completer<XFile?>();
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = 'video/*'
    ..style.display = 'none';
  void finish(web.Event _) {
    if (done.isCompleted) return;
    final f = input.files?.item(0);
    input.remove();
    done.complete(f == null ? null : _keep(f, f.name));
  }

  input.addEventListener('change', finish.toJS);
  input.addEventListener('cancel', finish.toJS);
  web.document.body!.append(input); // Safari ignores inputs that are not on the page
  input.click();
  return done.future;
}

VideoPlayerController localVideoController(String path) => VideoPlayerController.networkUrl(Uri.parse(path));

Future<_Compressor> _load() =>
    _module ??= importModule(Uri.parse(web.document.baseURI).resolve('video_compress.js').toString().toJS).toDart.then((m) => _Compressor(m));

/// A still from near the start of a video, or null if this browser can't read it.
Future<VideoPoster?> videoPoster(XFile video) async {
  final file = _files[video.path];
  if (file == null) return null;
  try {
    final jpeg = await (await _load()).poster(file).toDart;
    if (jpeg == null) return null;
    return VideoPoster.read((await jpeg.arrayBuffer().toDart).toDart.asUint8List());
  } catch (_) {
    _module = null;
    return null;
  }
}

/// Shrinks a picked video in the browser so it fits under [maxUploadBytes].
/// Returns null if it was cancelled, can't fit, or this browser has no video encoder. [onProgress] gets 0 to 1.
Future<XFile?> compressVideo(XFile video, {void Function(double)? onProgress}) async {
  final job = ++_job;
  final file = _files[video.path];
  if (file == null) return null;
  try {
    final m = await _load();
    if (job != _job) return null;
    final small = await m.compress(file, maxUploadBytes, ((JSNumber p) => onProgress?.call(p.toDartDouble)).toJS).toDart;
    if (small == null || job != _job) return null;
    if (small == file) return video; // already small
    return _keep(small, 'video.mp4');
  } catch (_) {
    _module = null; // e.g. the connection dropped while loading it: try again next time
    return null;
  }
}

Future<void> cancelCompress() async {
  _job++;
  try {
    (await _module)?.cancel();
  } catch (_) {}
}

/// Frees a picked or compressed video that is no longer shown.
void releaseVideo(XFile video) {
  if (_files.remove(video.path) != null) web.URL.revokeObjectURL(video.path);
}
