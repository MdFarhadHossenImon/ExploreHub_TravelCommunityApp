// Picking and shrinking videos. The phone app uses the system encoder, the web app uses the browser's.
export 'media_compress_io.dart' if (dart.library.js_interop) 'media_compress_web.dart';

/// Storage accepts files up to 50 MB. Bigger videos are compressed to fit before the upload; smaller ones go up as they are.
const maxUploadBytes = 50 * 1024 * 1024;
const maxPickVideoBytes = 1024 * 1024 * 1024;

/// "82 MB", "4.5 MB" or "300 KB".
String megabytes(int bytes) {
  final mb = bytes / (1024 * 1024);
  if (mb < 1) return '${(bytes / 1024).ceil()} KB';
  return '${mb < 10 ? mb.toStringAsFixed(1) : mb.round()} MB';
}
