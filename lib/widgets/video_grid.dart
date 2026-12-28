import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';
import 'package:visibility_detector/visibility_detector.dart';

import '../core/i18n.dart';
import '../core/video_link.dart';
import '../data/models.dart';
import '../screens/watch.dart';
import '../state/app_state.dart';
import 'common.dart';
import 'social_widgets.dart' show compact;

/// Instagram-style grid of tall 9:16 tiles, each with its view count. Tap one to watch it full screen.
class VideoGrid extends StatelessWidget {
  final List<Post> videos;
  final int columns;

  /// Which videos show a pin, and what the ⋮ button on each one does (your own profile only).
  final bool Function(Post)? pinned;
  final void Function(Post)? onMore;
  const VideoGrid(this.videos, {super.key, this.columns = 3, this.pinned, this.onMore});

  @override
  Widget build(BuildContext context) => GridView.builder(
        padding: EdgeInsets.zero,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: videos.length,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: columns, childAspectRatio: 9 / 16, crossAxisSpacing: 2, mainAxisSpacing: 2),
        itemBuilder: (c, i) => VideoTile(
          videos[i],
          onTap: () => go(context, WatchScreen(reels: videos, initial: i)),
          pinned: pinned?.call(videos[i]) ?? false,
          onMore: onMore == null ? null : () => onMore!(videos[i]),
        ),
      );
}

/// One video: its first frame, with the view count in the corner.
class VideoTile extends StatelessWidget {
  final Post post;
  final VoidCallback onTap;
  final double radius;
  final bool pinned;
  final VoidCallback? onMore;
  const VideoTile(this.post, {super.key, required this.onTap, this.radius = 0, this.pinned = false, this.onMore});

  @override
  Widget build(BuildContext context) {
    final views = context.watch<AppState>().viewsOf(post);
    final tile = Semantics(
      button: true,
      label: views == null ? tr('Video') : '${tr('Video')}, ${compact(views)} ${tr('views')}',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: Stack(fit: StackFit.expand, children: [
            post.imageSeed.startsWith('http') ? VideoThumb(post.imageSeed) : AppImage(post.imageSeed, radius: 0),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [Colors.transparent, Color(0xA6000000)], stops: [.7, 1], begin: Alignment.topCenter, end: Alignment.bottomCenter),
              ),
            ),
            Positioned(
              left: 5,
              right: 5,
              bottom: 5,
              child: Row(children: [
                const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 18),
                if (views != null) ...[
                  const SizedBox(width: 2),
                  Flexible(
                    child: Text(compact(views), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700)),
                  ),
                ],
              ]),
            ),
          ]),
        ),
      ),
    );
    return pinned || onMore != null ? PinnedTile(tile, pinned: pinned, onMore: onMore) : tile;
  }
}

/// A grid tile with a pin in one corner when it is pinned, and a ⋮ button in the other when [onMore] is set.
class PinnedTile extends StatelessWidget {
  final Widget child;
  final bool pinned;
  final VoidCallback? onMore;
  const PinnedTile(this.child, {super.key, required this.pinned, this.onMore});

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        child,
        if (pinned)
          Positioned(
            left: 5,
            top: 5,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(color: Color(0x99000000), shape: BoxShape.circle),
                child: Icon(Icons.push_pin_rounded, color: Colors.white, size: 15, semanticLabel: tr('Pinned')),
              ),
            ),
          ),
        if (onMore != null)
          Positioned(
            right: 0,
            top: 0,
            child: IconButton(
              tooltip: tr('More'),
              onPressed: onMore,
              icon: const Icon(Icons.more_vert_rounded, color: Colors.white, size: 20, shadows: [Shadow(color: Colors.black87, blurRadius: 6)]),
            ),
          ),
      ]);
}

/// A video as a still: its picture, or for older videos without one the first frame of the video itself,
/// which loads when it scrolls into view and is freed when it leaves.
class VideoThumb extends StatefulWidget {
  final String url;
  const VideoThumb(this.url, {super.key});
  @override
  State<VideoThumb> createState() => _VideoThumbState();
}

class _VideoThumbState extends State<VideoThumb> {
  /// Thumbnails load one after another, so opening a profile doesn't start a dozen downloads at once.
  static Future<void> _queue = Future.value();

  VideoPlayerController? _c;
  bool _visible = false;
  bool _queued = false;

  void _onVisibility(VisibilityInfo info) {
    if (!mounted) return;
    _visible = info.visibleFraction > 0;
    if (_visible) {
      if (_c == null && !_queued) {
        _queued = true;
        _queue = _queue.then((_) => _load());
      }
    } else if (_c?.value.isInitialized == true) {
      setState(_free);
    }
  }

  Future<void> _load() async {
    _queued = false;
    if (!mounted || !_visible || _c != null) return;
    // Phone browsers only paint a paused video when asked for a moment inside it.
    final c = VideoPlayerController.networkUrl(Uri.parse(kIsWeb ? '${widget.url}#t=0.1' : widget.url), videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true));
    _c = c;
    var ok = false;
    try {
      await c.initialize().timeout(const Duration(seconds: 12));
      ok = c.value.size.width > 0 && c.value.size.height > 0;
      if (ok && _c == c) await c.setVolume(0);
    } catch (_) {
      ok = false; // unsupported or broken file: the plain tile stays
    }
    if (_c != c) return; // disposed while loading
    if (!mounted || !_visible || !ok) {
      _free();
      return;
    }
    setState(() {});
  }

  void _free() {
    final c = _c;
    _c = null;
    c?.dispose();
  }

  @override
  void dispose() {
    _free();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final link = VideoLink.of(widget.url);
    if (link != null) return AppImage(link.poster, radius: 0);
    final c = _c;
    return VisibilityDetector(
      key: ValueKey('thumb-${identityHashCode(this)}'),
      onVisibilityChanged: _onVisibility,
      child: Stack(fit: StackFit.expand, children: [
        const DecoratedBox(
          decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF2A4A48), Color(0xFF101C1B)], begin: Alignment.topLeft, end: Alignment.bottomRight)),
        ),
        if (c != null && c.value.isInitialized)
          IgnorePointer(
            child: FittedBox(
              fit: BoxFit.cover,
              clipBehavior: Clip.hardEdge,
              child: SizedBox(width: c.value.size.width, height: c.value.size.height, child: VideoPlayer(c)),
            ),
          ),
      ]),
    );
  }
}
