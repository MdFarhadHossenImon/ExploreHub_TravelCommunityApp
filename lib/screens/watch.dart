import 'package:flutter/material.dart';
import '../core/i18n.dart';
import 'package:provider/provider.dart';

import '../core/env.dart';
import '../core/theme.dart';
import '../data/mock_data.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/rich_caption.dart' show plainText;
import '../widgets/pull_refresh.dart';
import '../widgets/feed_video.dart';
import '../widgets/share_post.dart';
import 'community.dart';
import 'place_detail.dart';

/// Vertical short-video discovery. Videos play with sound (unless you muted), tap to pause,
/// double tap left / right to jump 10 seconds, and Auto scroll moves to the next video when one ends.
class WatchScreen extends StatefulWidget {
  /// Only these videos, starting at [initial] (opened from a profile). Null: every video in the feed.
  final List<Post>? reels;
  final int initial;
  const WatchScreen({super.key, this.reels, this.initial = 0});
  @override
  State<WatchScreen> createState() => _WatchScreenState();
}

class _WatchScreenState extends State<WatchScreen> {
  late final _pages = PageController(initialPage: widget.initial);

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _next(int i, int count) {
    if (!watchAutoScroll.value || !_pages.hasClients || i + 1 >= count) return;
    _pages.nextPage(duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final reels = widget.reels ?? context.watch<AppState>().posts.where((p) => p.isVideo).toList();
    return Scaffold(
      backgroundColor: Colors.black,
      body: LayoutBuilder(builder: (context, box) {
        // Reels are always a 9:16 frame, centred, like Facebook.
        final w = (box.maxHeight * 9 / 16).clamp(0.0, box.maxWidth);
        final h = (w * 16 / 9).clamp(0.0, box.maxHeight);
        return Center(
          child: SizedBox(
            width: w,
            height: h,
            child: reels.isEmpty
                ? const EmptyState(Icons.videocam_outlined, 'No videos yet', 'Share a trip video from Community.')
                : Stack(children: [
                    PullRefresh(
                        child: ValueListenableBuilder<bool>(
                      valueListenable: watchAutoScroll,
                      builder: (context, auto, _) => PageView.builder(
                        controller: _pages,
                        physics: const AlwaysScrollableScrollPhysics(),
                        scrollDirection: Axis.vertical,
                        itemCount: reels.length,
                        itemBuilder: (c, i) => _Reel(reels[i], standalone: widget.reels != null, onEnded: auto ? () => _next(i, reels.length) : null),
                      ),
                    )),
                    Positioned(top: 0, right: 8, child: SafeArea(child: Padding(padding: const EdgeInsets.only(top: 6), child: _AutoScrollToggle()))),
                  ]),
          ),
        );
      }),
    );
  }
}

/// A small ⋮ button; its menu holds the Auto scroll option.
class _AutoScrollToggle extends StatelessWidget {
  Future<void> _open(BuildContext context) => showModalBottomSheet(
        context: context,
        constraints: const BoxConstraints(maxWidth: 560),
        builder: (c) => SafeArea(
          child: ValueListenableBuilder<bool>(
            valueListenable: watchAutoScroll,
            builder: (c, on, _) => Column(mainAxisSize: MainAxisSize.min, children: [
              const SizedBox(height: 8),
              SwitchListTile(
                secondary: Icon(Icons.swipe_up_rounded, color: C.primary),
                title: Text(tr('Auto scroll'), style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(tr('The next video starts when one ends'), style: TextStyle(color: C.muted, fontSize: 12)),
                value: on,
                activeColor: C.primary,
                onChanged: (v) {
                  setWatchAutoScroll(v);
                  say(v ? tr('Auto scroll on: the next video starts when one ends') : tr('Auto scroll off'));
                },
              ),
              const SizedBox(height: 8),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Material(
        color: const Color(0x66000000),
        shape: const CircleBorder(),
        child: IconButton(
          tooltip: tr('More options'),
          onPressed: () => _open(context),
          icon: const Icon(Icons.more_vert_rounded, color: Colors.white),
        ),
      );
}

class _Reel extends StatefulWidget {
  final Post post;
  final VoidCallback? onEnded;

  /// Opened on top of a profile: shows a back button instead of the tab title.
  final bool standalone;
  const _Reel(this.post, {this.onEnded, this.standalone = false});
  @override
  State<_Reel> createState() => _ReelState();
}

class _ReelState extends State<_Reel> {
  bool _playing = true;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = widget.post;
    final liked = s.likedPosts.contains(p.id);
    final place = p.placeId == null ? null : placeById(p.placeId as String);
    final title = plainText(p.videoTitle ?? '').trim();
    final caption = plainText(p.caption).trim();
    Widget action(IconData icon, String label, VoidCallback on, {Color color = Colors.white}) => Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Column(children: [
            IconButton(onPressed: on, icon: Icon(icon, color: color, size: 30)),
            Text(tr(label), style: const TextStyle(color: Colors.white, fontSize: 12)),
          ]),
        );
    final real = p.imageSeed.startsWith('http');
    return GestureDetector(
      onTap: real ? null : () => setState(() => _playing = !_playing),
      child: Stack(fit: StackFit.expand, children: [
        real ? FeedVideo(p.imageSeed, muteTop: true, smartFit: true, onEnded: widget.onEnded, onView: () => s.recordView(p)) : AppImage(p.imageSeed, radius: 0),
        const IgnorePointer(
            child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [Color(0x80102826), Colors.transparent, Color(0xCC0A1A19)], begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0, 0.5, 1]),
          ),
        )),
        Positioned(
          top: 0,
          left: 16,
          child: SafeArea(child: Padding(padding: EdgeInsets.only(top: 12), child: widget.standalone ? const BackCircle() : Text(tr('Watch & explore'), style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600)))),
        ),
        if (p.isVideo && !real)
          Positioned(
            left: 18,
            right: 18,
            bottom: 8,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: _playing
                  ? TweenAnimationBuilder<double>(
                      key: ValueKey(p.id),
                      tween: Tween(begin: 0, end: 1),
                      duration: const Duration(seconds: 8),
                      onEnd: () => widget.onEnded?.call(),
                      builder: (c, v, _) => LinearProgressIndicator(value: v, minHeight: 3, color: C.glow, backgroundColor: Colors.white30),
                    )
                  : LinearProgressIndicator(value: 0.4, minHeight: 3, color: C.glow, backgroundColor: Colors.white30),
            ),
          ),
        if (!_playing && !real) const Center(child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 84)),
        Positioned(
          right: 4,
          bottom: 30,
          child: Column(children: [
            action(liked ? Icons.favorite_rounded : Icons.favorite_border_rounded, '${p.likes}', () => s.toggleLike(p), color: liked ? C.danger : Colors.white),
            action(Icons.mode_comment_outlined, '${p.commentCount}', () => go(context, Scaffold(appBar: AppBar(title: Text(tr('Post'))), body: SingleChildScrollView(child: PostCard(p))))),
            action(s.savedPosts.contains(p.id) ? Icons.bookmark_rounded : Icons.bookmark_border_rounded, 'Save', () => s.toggleSavePost(p)),
            action(Icons.near_me_outlined, 'Share', () => sharePostSheet(context, p)),
          ]),
        ),
        Positioned(
          left: 16,
          right: 76,
          bottom: 28,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => openPostAuthor(context, p),
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Avatar(p.userSeed, name: p.userName, radius: 16),
                  const SizedBox(width: 8),
                  Flexible(child: Text(p.userName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600))),
                ]),
              ),
            ),
            const SizedBox(height: 10),
            // Uploaded videos use the caption as their title: show it once, not twice.
            if (title.isNotEmpty) Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w600)),
            if (title.isNotEmpty && caption.isNotEmpty && caption != title) const SizedBox(height: 4),
            if (caption.isNotEmpty && caption != title)
              Text(caption, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 13)),
            if (place != null) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: C.primary, foregroundColor: C.on, textStyle: const TextStyle(fontWeight: FontWeight.w700)),
                onPressed: () => go(context, PlaceDetailScreen(place: place, initialTab: 1)),
                icon: const Icon(Icons.alt_route_rounded, size: 18),
                label: Text('How to go to ${place.name}', overflow: TextOverflow.ellipsis),
              ),
            ],
          ]),
        ),
      ]),
    );
  }
}
