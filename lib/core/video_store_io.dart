import 'dart:io';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';

import 'video_store.dart';

/// A video that is saved on this device.
class StoredVideo {
  final File file;
  StoredVideo(this.file);

  VideoPlayerController controller() => VideoPlayerController.file(file, videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true));

  /// Only the web has something to free.
  void close() {}
}

final _running = <String, Future<StoredVideo?>>{};

@visibleForTesting
http.Client Function() videoStoreClient = http.Client.new;

Future<File> _fileFor(String url) async {
  final dir = Directory('${(await getTemporaryDirectory()).path}/videos');
  await dir.create(recursive: true);
  final parts = Uri.parse(url).pathSegments;
  final name = parts.skip(parts.length > 2 ? parts.length - 2 : 0).join('_').replaceAll(RegExp(r'[^\w.\-]'), '_');
  return File('${dir.path}/$name');
}

/// The saved copy of [url], downloading it first if needed. Null when that fails.
Future<StoredVideo?> openStoredVideo(String url) => _running[url] ??= _open(url).whenComplete(() {
      _running.remove(url); // no arrow: returning the removed future would make it wait for itself
    });

Future<StoredVideo?> _open(String url) async {
  try {
    final file = await _fileFor(url);
    if (await file.exists()) {
      await file.setLastModified(DateTime.now()); // recently watched ones are kept longest
      return StoredVideo(file);
    }
    final client = videoStoreClient();
    try {
      final r = await client.get(Uri.parse(url)).timeout(const Duration(seconds: 60));
      if (r.statusCode != 200) return null;
      // Written under another name first, so a half-saved file is never played.
      final part = File('${file.path}.part');
      await part.writeAsBytes(r.bodyBytes, flush: true);
      await part.rename(file.path);
    } finally {
      client.close();
    }
    await _trim(file);
    return StoredVideo(file);
  } catch (_) {
    return null;
  }
}

Future<void> _trim(File justSaved) async {
  final files = [await for (final f in justSaved.parent.list()) if (f is File && f.path != justSaved.path) (f, await f.lastModified())]
    ..sort((a, b) => a.$2.compareTo(b.$2));
  for (final f in files.take((files.length + 1 - maxStoredVideos).clamp(0, files.length))) {
    try { await f.$1.delete(); } catch (_) {}
  }
}

/// Forgets a saved copy that doesn't play.
Future<void> dropStoredVideo(String url) async {
  try { await (await _fileFor(url)).delete(); } catch (_) {}
}
