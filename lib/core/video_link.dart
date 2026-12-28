/// What an uploaded video's address says about it. New uploads are named "<time>_<width>x<height>_<KB>k.mp4"
/// and have a still picture next to them ("....jpg"), so a feed can draw the post without downloading the video.
/// Older videos have plain names: [VideoLink.of] returns null for them.
class VideoLink {
  final int width, height, bytes;
  final String poster;
  const VideoLink._(this.width, this.height, this.bytes, this.poster);

  static final _named = RegExp(r'_(\d{1,5})x(\d{1,5})_(\d{1,7})k\.mp4$');

  static VideoLink? of(String url) {
    final m = _named.firstMatch(url);
    if (m == null) return null;
    final w = int.parse(m[1]!), h = int.parse(m[2]!);
    if (w == 0 || h == 0) return null;
    return VideoLink._(w, h, int.parse(m[3]!) * 1024, '${url.substring(0, url.length - 4)}.jpg');
  }

  /// The end of the file name for a video of this shape and size, without the extension.
  static String suffix(int width, int height, int bytes) => '_${width}x${height}_${(bytes / 1024).ceil()}k';

  double get aspect => width / height;

  /// Small enough to download in one go and keep on the device. Longer videos are streamed.
  bool get keep => bytes <= 8 * 1024 * 1024;
}
