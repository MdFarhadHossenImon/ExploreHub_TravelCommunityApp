// Keeps short videos on the device (app cache on phones, browser cache on the web), so watching one again,
// or letting it loop, downloads nothing. iPhone browsers don't cache streamed videos by themselves.
export 'video_store_io.dart' if (dart.library.js_interop) 'video_store_web.dart';

/// How many videos to keep; the oldest ones go first.
const maxStoredVideos = 30;
