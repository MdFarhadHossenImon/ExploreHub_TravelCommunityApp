import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../core/i18n.dart';
import '../core/media_compress.dart';

/// Plays a video from the phone before it is posted: muted and looping, tap to pause or play.
class VideoPreview extends StatefulWidget {
  final String path;

  /// Holds the video still, e.g. while it is being compressed.
  final bool paused;
  const VideoPreview(this.path, {super.key, this.paused = false});
  @override
  State<VideoPreview> createState() => _VideoPreviewState();
}

class _VideoPreviewState extends State<VideoPreview> {
  late final VideoPlayerController _c = localVideoController(widget.path);
  bool _failed = false;
  bool _muted = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      await _c.initialize().timeout(const Duration(seconds: 20));
      if (!mounted) return;
      if (_c.value.size.isEmpty) throw StateError('no picture'); // sound but no image: the phone can't decode it
      await _c.setLooping(true);
      await _c.setVolume(0); // browsers only start videos by themselves when muted
      if (!widget.paused && mounted) await _c.play();
    } catch (_) {
      if (mounted) setState(() => _failed = true);
      return;
    }
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(VideoPreview old) {
    super.didUpdateWidget(old);
    if (old.paused == widget.paused || !_c.value.isInitialized) return;
    widget.paused ? _c.pause() : _c.play();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return AspectRatio(
        aspectRatio: 4 / 3,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(tr("This video format can't be previewed here."), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
          ),
        ),
      );
    }
    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: _c,
      builder: (context, v, _) {
        if (!v.isInitialized) {
          return const AspectRatio(aspectRatio: 4 / 3, child: Center(child: CircularProgressIndicator(color: Colors.white)));
        }
        return AspectRatio(
          aspectRatio: v.aspectRatio,
          child: Stack(fit: StackFit.expand, children: [
            VideoPlayer(_c),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.paused ? null : () => v.isPlaying ? _c.pause() : _c.play(),
              child: v.isPlaying || widget.paused ? null : const Center(child: Icon(Icons.play_circle_fill_rounded, color: Colors.white, size: 64)),
            ),
            if (!widget.paused)
              Positioned(
                right: 8,
                bottom: 8,
                child: Material(
                  color: const Color(0x99000000),
                  shape: const CircleBorder(),
                  child: IconButton(
                    tooltip: _muted ? tr('Sound on') : tr('Mute'),
                    onPressed: () {
                      setState(() => _muted = !_muted);
                      _c.setVolume(_muted ? 0 : 1);
                    },
                    icon: Icon(_muted ? Icons.volume_off_rounded : Icons.volume_up_rounded, color: Colors.white, size: 20),
                  ),
                ),
              ),
          ]),
        );
      },
    );
  }
}
