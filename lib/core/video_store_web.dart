import 'dart:js_interop';

import 'package:video_player/video_player.dart';
import 'package:web/web.dart' as web;

import 'video_store.dart';

const _cacheName = 'explorehub-videos';

/// A video that is saved in this browser.
class StoredVideo {
  final String _address;
  StoredVideo(web.Blob blob) : _address = web.URL.createObjectURL(blob);

  VideoPlayerController controller() => VideoPlayerController.networkUrl(Uri.parse(_address), videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true));

  /// Frees the memory. Call it after the player is gone.
  void close() => web.URL.revokeObjectURL(_address);
}

final _running = <String, Future<web.Blob?>>{};

/// The saved copy of [url], downloading it first if needed. Null when that fails.
Future<StoredVideo?> openStoredVideo(String url) async {
  final blob = await (_running[url] ??= _blob(url).whenComplete(() {
    _running.remove(url); // no arrow: returning the removed future would make it wait for itself
  }));
  return blob == null ? null : StoredVideo(blob);
}

Future<web.Blob?> _blob(String url) async {
  // Private windows can refuse storage: the video still plays, it just isn't kept.
  web.Cache? cache;
  try {
    cache = await web.window.caches.open(_cacheName).toDart;
    final hit = await cache.match(url.toJS).toDart;
    if (hit != null) return await hit.blob().toDart;
  } catch (_) {}
  try {
    final r = await web.window.fetch(url.toJS).toDart;
    if (r.status != 200) return null;
    final blob = await r.blob().toDart;
    if (cache != null) await _save(cache, url, blob);
    return blob;
  } catch (_) {
    return null;
  }
}

Future<void> _save(web.Cache cache, String url, web.Blob blob) async {
  try {
    final headers = web.Headers()..append('content-type', 'video/mp4');
    await cache.put(url.toJS, web.Response(blob, web.ResponseInit(headers: headers))).toDart;
    final keys = (await cache.keys().toDart).toDart; // oldest first
    for (final k in keys.take((keys.length - maxStoredVideos).clamp(0, keys.length))) {
      await cache.delete(k).toDart;
    }
  } catch (_) {}
}

/// Forgets a saved copy that doesn't play.
Future<void> dropStoredVideo(String url) async {
  try {
    await (await web.window.caches.open(_cacheName).toDart).delete(url.toJS).toDart;
  } catch (_) {}
}
