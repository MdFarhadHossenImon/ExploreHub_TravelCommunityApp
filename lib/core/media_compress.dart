// Picking and shrinking videos. The phone app uses the system encoder, the web app uses the browser's.
import 'dart:typed_data';
import 'dart:ui' as ui;

export 'media_compress_io.dart' if (dart.library.js_interop) 'media_compress_web.dart';

/// Storage accepts files up to 50 MB. Videos are compressed before the upload, always to less than this.
const maxUploadBytes = 50 * 1024 * 1024;
const maxPickVideoBytes = 1024 * 1024 * 1024;

/// "82 MB", "4.5 MB" or "300 KB".
String megabytes(int bytes) {
  final mb = bytes / (1024 * 1024);
  if (mb < 1) return '${(bytes / 1024).ceil()} KB';
  return '${mb < 10 ? mb.toStringAsFixed(1) : mb.round()} MB';
}

/// The still picture shown for a video before it plays. Its shape is the video's shape.
class VideoPoster {
  final Uint8List jpeg;
  final int width, height;
  const VideoPoster(this.jpeg, this.width, this.height);

  /// Null when [jpeg] is missing or isn't a picture.
  static Future<VideoPoster?> read(Uint8List? jpeg) async {
    if (jpeg == null || jpeg.isEmpty) return null;
    try {
      final image = (await (await ui.instantiateImageCodec(jpeg)).getNextFrame()).image;
      final poster = VideoPoster(jpeg, image.width, image.height);
      image.dispose();
      return poster;
    } catch (_) {
      return null;
    }
  }
}
