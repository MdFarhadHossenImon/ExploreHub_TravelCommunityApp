import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/i18n.dart';
import 'package:video_player/video_player.dart';
import 'package:visibility_detector/visibility_detector.dart';

import '../core/theme.dart';
import '../core/video_link.dart';
import '../core/video_store.dart';
import 'common.dart';

/// Inline video for feeds: starts muted when most of it is on screen and pauses when it scrolls away.
/// Tap to pause or play; the speaker button turns sound on.
/// Width / height of each video once it has loaded, so feeds can size posts like the real video (16:9, 9:16, ...).
final videoAspects = ValueNotifier<Map<String, double>>({});

/// Width / height of a video: from its file name, or once it has loaded. Null while unknown.
double? videoAspect(String url) => VideoLink.of(url)?.aspect ?? videoAspects.value[url];

/// Sound for every video, like Facebook: on by default; once you mute, videos stay muted until you turn it back on.
final videoSound = ValueNotifier<bool>(true);

/// Watch: jump to the next video when one ends.
final watchAutoScroll = ValueNotifier<bool>(false);

/// Browsers only allow sound after the person has tapped the page once.
bool _gestured = !kIsWeb;
void markUserGesture() => _gestured = true;

Future<void> loadVideoPrefs() async {
  try {
    final p = await SharedPreferences.getInstance();
    videoSound.value = p.getBool('video_sound') ?? true;
    watchAutoScroll.value = p.getBool('watch_autoscroll') ?? false;
  } catch (_) {}
}

Future<void> setVideoSound(bool on) async {
  videoSound.value = on;
  try { await (await SharedPreferences.getInstance()).setBool('video_sound', on); } catch (_) {}
}

Future<void> setWatchAutoScroll(bool on) async {
  watchAutoScroll.value = on;
  try { await (await SharedPreferences.getInstance()).setBool('watch_autoscroll', on); } catch (_) {}
}

/// For tests: how many feed videos are currently allowed to play.
@visibleForTesting
int debugActiveFeedVideos() => _FeedVideoState._onScreen.keys.where((v) => v._visible).length;

class FeedVideo extends StatefulWidget {
  final String url;
  final BoxFit fit;

  /// Start playing as soon as it is visible (feed, Watch). Off: wait for a tap.
  final bool autoplay;

  /// Put the sound button in the top-right corner (Watch, where the right edge holds like / comment / save).
  final bool muteTop;

  /// Fill the frame with tall videos, letterbox wide ones (reels).
  final bool smartFit;

  /// Called once when the video reaches its end; the video then stops looping (Watch auto scroll).
  final VoidCallback? onEnded;

  /// Called once when the person has watched two seconds: that counts as a view.
  final VoidCallback? onView;
  const FeedVideo(this.url, {super.key, this.fit = BoxFit.cover, this.autoplay = true, this.muteTop = false, this.smartFit = false, this.onEnded, this.onView});

  @override
  State<FeedVideo> createState() => _FeedVideoState();
}

class _FeedVideoState extends State<FeedVideo> {
  VideoPlayerController? _c;
  late VideoLink? _link = VideoLink.of(widget.url);

  /// The copy saved on this device that [_c] is playing, if any.
  StoredVideo? _stored;
  bool _loading = false;
  bool _useStore = true;
  bool _failed = false;
  bool _visible = false;

  /// False while another tab or a full screen covers this one. Those keep this widget alive,
  /// and the visibility detector doesn't always report it, so the video would play on unseen.
  bool _shown = true;

  /// Where the video was when its tab was hidden, so it goes on from there.
  Duration? _resumeAt;
  bool _userPaused = false;
  bool _ended = false;
  bool _retried = false;
  bool _viewed = false;
  int _seekFlash = 0; // -1 back, 1 forward
  Timer? _flashTimer;

  /// Muted when the person muted, or (on the web) before their first tap, when browsers block sound.
  bool get _muted => !videoSound.value || !_gestured;

  @override
  void initState() {
    super.initState();
    videoSound.addListener(_applySound);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Hidden tabs and covered screens have their tickers turned off.
    final shown = TickerMode.of(context);
    if (shown == _shown) return;
    _shown = shown;
    if (!shown) {
      _resumeAt = _c?.value.position;
      if (_tapped == this) _tapped = null;
      _c?.pause();
    }
    // After this frame: choosing the active video rebuilds other videos too.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _arbitrate();
    });
  }

  @override
  void didUpdateWidget(FeedVideo old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) _link = VideoLink.of(widget.url);
    if ((old.onEnded == null) != (widget.onEnded == null)) _c?.setLooping(widget.onEnded == null);
  }

  void _applySound() {
    final c = _c;
    if (c != null && c.value.isInitialized) c.setVolume(_muted ? 0 : 1);
    if (mounted) setState(() {});
  }

  Future<void> _ensure() async {
    if (_c != null || _failed || _loading) return;
    StoredVideo? stored;
    if (_useStore && (_link?.keep ?? false)) {
      _loading = true;
      if (mounted) setState(() {});
      stored = await _openStored();
      _loading = false;
      if (!mounted || !_onScreen.containsKey(this)) {
        stored?.close(); // scrolled away in the meantime: it is saved for next time
        return;
      }
    }
    final c = stored?.controller() ?? VideoPlayerController.networkUrl(Uri.parse(widget.url), videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true));
    _c = c;
    _stored = stored;
    try {
      // A video that never loads (unsupported codec, broken link) shows a message instead of a black box.
      await c.initialize().timeout(const Duration(seconds: 20));
      if (_c != c) return; // released while loading (scrolled away)
      final sz = c.value.size;
      if (sz.width <= 0 || sz.height <= 0) throw StateError('no picture'); // e.g. HEVC .mov: sound but no image
      if (sz.width > 0 && sz.height > 0 && videoAspects.value[widget.url] == null) {
        videoAspects.value = {...videoAspects.value, widget.url: sz.width / sz.height};
      }
      await c.setLooping(widget.onEnded == null);
      await c.setVolume(_muted ? 0 : 1);
      final at = _resumeAt;
      _resumeAt = null;
      if (at != null && at > Duration.zero) await c.seekTo(at);
      if (_c != c) return;
      c.addListener(_tick);
      if (!mounted) return;
      setState(() {});
      if (_visible && widget.autoplay && !_userPaused) await c.play();
    } catch (_) {
      if (_c != c) return; // released while loading, not a broken video
      if (stored != null) {
        // The saved copy is damaged: forget it and stream the video instead.
        _useStore = false;
        _release();
        await dropStoredVideo(widget.url);
        if (mounted && _onScreen.containsKey(this)) await _ensure();
        return;
      }
      if (mounted) setState(() => _failed = true);
    }
  }

  /// The saved copy, or null to stream instead: on a slow connection streaming starts sooner,
  /// and the download goes on in the background for next time.
  Future<StoredVideo?> _openStored() async {
    var late = false;
    final open = openStoredVideo(widget.url).then((v) {
      if (!late) return v;
      v?.close();
      return null;
    });
    return open.timeout(const Duration(seconds: 5), onTimeout: () {
      late = true;
      return null;
    });
  }

  void _tick() {
    final c = _c;
    if (c == null) return;
    // The browser refused to start with sound: start again muted.
    if (c.value.hasError && !_retried) {
      _retried = true;
      _gestured = false;
      _release();
      _ensure();
      return;
    }
    final v = c.value;
    if (!_viewed && v.isPlaying && (v.position >= const Duration(seconds: 2) || (v.duration > Duration.zero && v.duration < const Duration(seconds: 2)))) {
      _viewed = true;
      widget.onView?.call();
    }
    if (widget.onEnded != null && v.isInitialized && v.duration > Duration.zero && !v.isPlaying && v.position >= v.duration - const Duration(milliseconds: 300)) {
      if (!_ended) {
        _ended = true;
        widget.onEnded!();
      }
    } else if (v.isPlaying) {
      _ended = false;
    }
    if (mounted) setState(() {});
  }

  // Only one video plays at a time: the one most visible on screen (or the one the person tapped).
  static final Map<_FeedVideoState, double> _onScreen = {};
  static _FeedVideoState? _tapped;

  static void _arbitrate() {
    _FeedVideoState? best;
    var bestF = 0.6;
    final t = _tapped;
    if (t != null && t._shown && (_onScreen[t] ?? 0) > 0.3) {
      best = t;
    } else {
      _tapped = null;
      for (final e in _onScreen.entries) {
        if (!e.key.widget.autoplay || !e.key._shown) continue;
        if (e.value > bestF || (e.value == bestF && best == null)) {
          best = e.key;
          bestF = e.value;
        }
      }
    }
    for (final v in _onScreen.keys.toList()) {
      v._setActive(v == best);
    }
  }

  void _setActive(bool on) {
    if (on == _visible) return;
    _visible = on;
    if (!mounted) return;
    if (on) {
      if (widget.autoplay || _tapped == this) _ensure();
      if (_c?.value.isInitialized == true && !_userPaused) {
        _c!.setVolume(_muted ? 0 : 1);
        _c!.play();
      }
    } else {
      _c?.pause();
    }
    setState(() {});
  }

  void _onVisibility(VisibilityInfo info) {
    if (!mounted) return;
    final f = info.visibleFraction;
    // Load early when the video is short, or when only the video itself can tell the post's shape.
    // Long ones show their still picture and load when it is their turn to play.
    if (f > 0 && widget.autoplay && (_link?.keep ?? true)) {
      _onScreen[this] = f;
      _ensure();
    }
    if (f <= 0) {
      _onScreen.remove(this);
      _setActive(false);
      _release(); // free the video while it is off screen: keeps scrolling smooth on phones
    } else {
      _onScreen[this] = f;
    }
    _arbitrate();
  }

  /// Drops the player of a video that scrolled away; it loads again when it comes back.
  void _release() {
    final c = _c;
    if (c == null) return;
    final stored = _stored;
    c.removeListener(_tick);
    _c = null;
    _stored = null;
    c.dispose().whenComplete(() => stored?.close());
  }

  Future<void> _togglePlay() async {
    markUserGesture();
    await _ensure();
    final c = _c;
    if (c == null || !c.value.isInitialized || !_shown) return;
    if (c.value.isPlaying) {
      _userPaused = true;
      await c.pause();
    } else {
      _userPaused = false;
      _tapped = this; // the tapped video wins; any other playing video stops
      _arbitrate();
      await c.setVolume(_muted ? 0 : 1);
      await c.play();
    }
  }

  /// Jump [seconds] forward (or back when negative).
  Future<void> _seek(int seconds) async {
    markUserGesture();
    final c = _c;
    if (c == null || !c.value.isInitialized) return;
    var to = c.value.position + Duration(seconds: seconds);
    if (to < Duration.zero) to = Duration.zero;
    if (to > c.value.duration) to = c.value.duration;
    await c.seekTo(to);
    _flashTimer?.cancel();
    setState(() => _seekFlash = seconds < 0 ? -1 : 1);
    _flashTimer = Timer(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => _seekFlash = 0);
    });
  }

  Future<void> _toggleSound() async {
    final wasMuted = _muted;
    markUserGesture();
    await setVideoSound(wasMuted); // muted -> sound on, and the other way round
    _applySound();
    final c = _c;
    if (c != null && c.value.isInitialized && !c.value.isPlaying && !_userPaused) await c.play();
  }

  @override
  void dispose() {
    _onScreen.remove(this);
    if (_tapped == this) _tapped = null;
    _flashTimer?.cancel();
    videoSound.removeListener(_applySound);
    _release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    final ready = c != null && c.value.isInitialized;
    Widget seekButton(IconData icon, int secs) => Material(
          color: const Color(0x66000000),
          shape: const CircleBorder(),
          child: IconButton(iconSize: 30, onPressed: () => _seek(secs), icon: Icon(icon, color: Colors.white), tooltip: secs < 0 ? tr('Back 10 seconds') : tr('Forward 10 seconds')),
        );
    return VisibilityDetector(
      key: ValueKey('vid-${widget.url}'),
      onVisibilityChanged: _onVisibility,
      child: LayoutBuilder(builder: (context, box) {
        return ClipRect(child: Stack(fit: StackFit.expand, children: [
          // Poster while the video loads: a soft gradient instead of a plain black box.
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [Color(0xFF2A4A48), Color(0xFF101C1B)], begin: Alignment.topLeft, end: Alignment.bottomRight),
            ),
          ),
          if (_link != null && !_failed)
            AppImage(_link!.poster, radius: 0, fit: widget.smartFit ? (_link!.aspect > 1 ? BoxFit.contain : BoxFit.cover) : widget.fit),
          if (ready)
            FittedBox(
              fit: widget.smartFit ? (c.value.aspectRatio > 1 ? BoxFit.contain : BoxFit.cover) : widget.fit,
              clipBehavior: Clip.hardEdge,
              child: SizedBox(width: c.value.size.width, height: c.value.size.height, child: VideoPlayer(c)),
            ),
          // Tap layer on top of the video: tap = pause / play, double tap left / right = back / forward 10 s.
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _togglePlay,
              onDoubleTapDown: ready ? (d) => _seek(d.localPosition.dx < box.maxWidth / 2 ? -10 : 10) : null,
              onDoubleTap: ready ? () {} : null,
              child: const SizedBox.expand(),
            ),
          ),
          if (_failed)
            Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(tr('This video format can\'t play here. MP4 videos work everywhere.'), textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 13)),
              ),
            )
          else if (!ready)
            IgnorePointer(
              child: Center(
                child: _visible || !widget.autoplay
                    ? (c == null && !_loading
                        ? const Icon(Icons.play_circle_fill_rounded, color: Colors.white, size: 64)
                        : const SizedBox(width: 34, height: 34, child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white)))
                    : const Icon(Icons.play_circle_fill_rounded, color: Colors.white, size: 64),
              ),
            )
          else if (!c.value.isPlaying)
            Center(
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                seekButton(Icons.replay_10_rounded, -10),
                const SizedBox(width: 18),
                GestureDetector(onTap: _togglePlay, child: const Icon(Icons.play_circle_fill_rounded, color: Colors.white, size: 64)),
                const SizedBox(width: 18),
                seekButton(Icons.forward_10_rounded, 10),
              ]),
            ),
          if (_seekFlash != 0)
            IgnorePointer(
              child: Align(
                alignment: _seekFlash < 0 ? const Alignment(-0.6, 0) : const Alignment(0.6, 0),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(color: const Color(0x88000000), borderRadius: BorderRadius.circular(30)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(_seekFlash < 0 ? Icons.fast_rewind_rounded : Icons.fast_forward_rounded, color: Colors.white, size: 22),
                    const SizedBox(width: 6),
                    Text(tr('10 sec'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                  ]),
                ),
              ),
            ),
          if (ready) ...[
            Positioned(
              right: 10,
              top: widget.muteTop ? 52 : null,
              bottom: widget.muteTop ? null : 56,
              child: Material(
                color: const Color(0x99000000),
                shape: const CircleBorder(),
                child: IconButton(
                  tooltip: _muted ? tr('Sound on') : tr('Mute'),
                  onPressed: _toggleSound,
                  icon: Icon(_muted ? Icons.volume_off_rounded : Icons.volume_up_rounded, color: Colors.white, size: 20),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: SizedBox(
                height: 14,
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: VideoProgressIndicator(c,
                      allowScrubbing: true, padding: const EdgeInsets.only(top: 10), colors: VideoProgressColors(playedColor: C.glow, bufferedColor: Colors.white24, backgroundColor: Colors.white10)),
                ),
              ),
            ),
          ],
        ]));
      }),
    );
  }
}

/// Picks a video player for http video links, or a photo otherwise.
Widget mediaView(String seed, {required bool isVideo, double radius = 0, bool autoplay = true, VoidCallback? onView}) {
  if (isVideo && seed.startsWith('http')) {
    return ClipRRect(borderRadius: BorderRadius.circular(radius), child: FeedVideo(seed, autoplay: autoplay, onView: onView));
  }
  return AppImage(seed, radius: radius);
}
