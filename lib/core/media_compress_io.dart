import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:video_compress/video_compress.dart';
import 'package:video_player/video_player.dart';

import 'media_compress.dart';

int _job = 0;

Future<XFile?> pickVideo() => ImagePicker().pickVideo(source: ImageSource.gallery);

VideoPlayerController localVideoController(String path) => VideoPlayerController.file(File(path));

/// Shrinks a picked video so it fits under [maxUploadBytes]: 720p first, then smaller sizes.
/// Returns null if it was cancelled or still doesn't fit. [onProgress] gets 0 to 1.
Future<XFile?> compressVideo(XFile video, {void Function(double)? onProgress}) async {
  final job = ++_job;
  final sub = VideoCompress.compressProgress$.subscribe((p) => onProgress?.call((p / 100).clamp(0, 1).toDouble()));
  try {
    for (final q in [VideoQuality.Res1280x720Quality, VideoQuality.Res960x540Quality, VideoQuality.Res640x480Quality, VideoQuality.LowQuality]) {
      final info = await VideoCompress.compressVideo(video.path, quality: q, deleteOrigin: false, includeAudio: true);
      if (job != _job) return null;
      final file = info?.file;
      if (file == null) continue;
      if (await file.length() <= maxUploadBytes) return XFile(file.path);
      await file.delete();
    }
  } catch (_) {
    return null;
  } finally {
    sub.unsubscribe();
  }
  return null;
}

/// A still from near the start of a video, or null if it can't be read.
Future<VideoPoster?> videoPoster(XFile video) async {
  try {
    return await VideoPoster.read(await VideoCompress.getByteThumbnail(video.path, quality: 70, position: 0));
  } catch (_) {
    return null;
  }
}

Future<void> cancelCompress() async {
  _job++;
  if (VideoCompress.isCompressing) await VideoCompress.cancelCompression();
}

/// Only the web keeps picked files in memory.
void releaseVideo(XFile video) {}
