import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/i18n.dart';
import '../core/theme.dart';
import '../data/backend.dart';
import '../data/models.dart';
import '../data/profile_extras.dart';
import '../data/social.dart' show meId;
import '../state/app_state.dart';
import 'common.dart';
import 'feed_video.dart';
import 'rich_caption.dart' show plainText;
import 'video_grid.dart';

/// A still picture of a post's photo or video.
Widget postThumb(Post p) => p.isVideo && p.imageSeed.startsWith('http') ? VideoThumb(p.imageSeed) : AppImage(p.imageSeed, radius: 0);

/// Pin or unpin [p], and say what happened.
Future<void> pinPost(BuildContext context, Post p) async {
  final s = context.read<AppState>();
  final on = !s.isPinned(p);
  if (await s.togglePin(p) && context.mounted) toast(context, on ? 'Pinned to the top of your profile' : 'Unpinned from your profile');
}

/// What you can do with one of your own photos or videos from the profile grid.
Future<void> showOwnPostSheet(BuildContext context, Post p) async {
  final pinned = context.read<AppState>().isPinned(p);
  final pick = await showModalBottomSheet<String>(
    context: context,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (c) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const SizedBox(height: 8),
        ListTile(
          leading: Icon(Icons.push_pin_outlined, color: C.primary),
          title: Text(tr(pinned ? 'Unpin from profile' : 'Pin to profile')),
          onTap: () => Navigator.pop(c, 'pin'),
        ),
        ListTile(leading: Icon(Icons.auto_awesome_outlined, color: C.primary), title: Text(tr('Add to Featured')), onTap: () => Navigator.pop(c, 'feature')),
        const SizedBox(height: 8),
      ]),
    ),
  );
  if (!context.mounted) return;
  if (pick == 'pin') await pinPost(context, p);
  if (pick == 'feature' && context.mounted) await addToFeatured(context, p);
}

/// Adds [p] to one of your highlights, or starts a new one with it.
Future<void> addToFeatured(BuildContext context, Post p) async {
  final s = context.read<AppState>();
  final list = s.extrasOf(meId).highlights;
  if (list.isEmpty) return go<void>(context, HighlightEditor(start: p));
  final pick = await showModalBottomSheet<Object>(
    context: context,
    isScrollControlled: true,
    constraints: BoxConstraints(maxWidth: 560, maxHeight: MediaQuery.sizeOf(context).height * .7),
    builder: (c) => SafeArea(
      child: ListView(shrinkWrap: true, padding: const EdgeInsets.symmetric(vertical: 12), children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 8), child: Text(tr('Add to Featured'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17))),
        ListTile(
          leading: CircleAvatar(radius: 22, backgroundColor: C.tint, child: Icon(Icons.add_rounded, color: C.primary)),
          title: Text(tr('New collection')),
          onTap: () => Navigator.pop(c, 'new'),
        ),
        for (final h in list)
          ListTile(
            leading: ClipOval(child: SizedBox(width: 44, height: 44, child: postThumb(h.posts.first))),
            title: Text(h.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: h.posts.any((x) => x.id == p.id) ? Icon(Icons.check_rounded, color: C.primary) : null,
            onTap: () => Navigator.pop(c, h),
          ),
      ]),
    ),
  );
  if (!context.mounted || pick == null) return;
  if (pick is! Highlight) return go<void>(context, HighlightEditor(start: p));
  if (pick.posts.any((x) => x.id == p.id)) return toast(context, 'Already in this collection');
  if (pick.posts.length >= maxHighlightPosts) return toast(context, 'You can add up to 30 photos and videos.');
  if (await s.saveHighlight(id: pick.id, title: pick.title, posts: [...pick.posts, p]) && context.mounted) toast(context, 'Added to Featured');
}

/// The row of circles on a profile. Hidden on other people's profiles when they have none.
class FeaturedRow extends StatelessWidget {
  final String userKey;
  const FeaturedRow(this.userKey, {super.key});

  @override
  Widget build(BuildContext context) {
    final isMe = userKey == meId;
    final list = context.watch<AppState>().extrasOf(userKey).highlights;
    if (list.isEmpty && !isMe) return const SizedBox.shrink();
    Widget circle({required Widget child, required String label, required VoidCallback onTap, VoidCallback? onLong}) => Semantics(
          button: true,
          label: label,
          excludeSemantics: true,
          onTap: onTap,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onTap,
            onLongPress: onLong,
            child: SizedBox(
              width: 80,
              child: Column(children: [
                Container(
                  width: 70,
                  height: 70,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: C.line, width: 2)),
                  child: ClipOval(child: child),
                ),
                const SizedBox(height: 6),
                Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr('Featured'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
        if (list.isEmpty) Padding(padding: const EdgeInsets.only(top: 3), child: Text(tr('Show your best photos and videos here.'), style: TextStyle(color: C.muted, fontSize: 12.5))),
        const SizedBox(height: 10),
        SizedBox(
          height: 100,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            if (isMe)
              circle(
                label: tr('New'),
                onTap: () => go(context, const HighlightEditor()),
                child: ColoredBox(color: C.card, child: Center(child: Icon(Icons.add_rounded, size: 30, color: C.primary))),
              ),
            for (final h in list)
              circle(
                label: h.title,
                onTap: () => go(context, HighlightViewer(h, isMe: isMe)),
                onLong: isMe ? () => go(context, HighlightEditor(edit: h)) : null,
                child: postThumb(h.posts.first),
              ),
          ]),
        ),
      ]),
    );
  }
}

/// Full-screen player for one highlight: photos move on after five seconds, videos when they end.
class HighlightViewer extends StatefulWidget {
  final Highlight highlight;
  final bool isMe;
  const HighlightViewer(this.highlight, {super.key, this.isMe = false});
  @override
  State<HighlightViewer> createState() => _HighlightViewerState();
}

class _HighlightViewerState extends State<HighlightViewer> with SingleTickerProviderStateMixin {
  int _i = 0;
  late final _timer = AnimationController(vsync: this, duration: const Duration(seconds: 5))
    ..addStatusListener((st) {
      if (st == AnimationStatus.completed) _next();
    });

  List<Post> get _posts => widget.highlight.posts;
  Post get _post => _posts[_i];
  bool get _isPlayer => _post.isVideo && _post.imageSeed.startsWith('http');

  @override
  void initState() {
    super.initState();
    _start();
  }

  void _start() {
    if (_isPlayer) {
      _timer.value = 0;
    } else {
      _timer.forward(from: 0);
    }
  }

  void _resume() {
    if (!_isPlayer) _timer.forward();
  }

  void _show(int i) {
    setState(() => _i = i);
    _start();
  }

  void _next() {
    if (!mounted) return;
    if (_i + 1 < _posts.length) {
      _show(_i + 1);
    } else if (ModalRoute.of(context)?.isCurrent ?? false) {
      Navigator.of(context).pop();
    }
  }

  void _prev() => _show(_i == 0 ? 0 : _i - 1);

  @override
  void dispose() {
    _timer.dispose();
    super.dispose();
  }

  Future<void> _menu(String v) async {
    final s = context.read<AppState>();
    if (v == 'edit') {
      Navigator.of(context).pushReplacement(FastRoute<void>(HighlightEditor(edit: widget.highlight)));
      return;
    }
    final ok = await confirmDeleteHighlight(context);
    if (!mounted) return;
    if (!ok) return _resume();
    if (await s.deleteHighlight(widget.highlight)) {
      if (mounted) Navigator.of(context).pop();
    } else {
      _resume();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final p = _post;
    final caption = plainText(p.caption).trim();
    final size = MediaQuery.sizeOf(context);
    Widget zone(Alignment side, VoidCallback onTap) => Positioned.fill(
          top: 130,
          bottom: 90,
          child: Align(
            alignment: side,
            child: FractionallySizedBox(
              // The middle of a video stays free, so a tap there pauses it.
              widthFactor: _isPlayer ? .3 : .5,
              heightFactor: 1,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onTap,
                onLongPressStart: (_) => _timer.stop(),
                onLongPressEnd: (_) => _resume(),
              ),
            ),
          ),
        );
    return Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: AspectRatio(
          aspectRatio: size.width < 600 ? size.aspectRatio : 9 / 16,
          child: Stack(fit: StackFit.expand, children: [
            if (_isPlayer)
              FeedVideo(p.imageSeed, key: ValueKey(p.id), smartFit: true, muteTop: true, onEnded: _next, onView: () => s.recordView(p))
            else
              AppImage(p.imageSeed, key: ValueKey(p.id), radius: 0, fit: BoxFit.contain),
            const IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                      colors: [Color(0x99000000), Colors.transparent, Colors.transparent, Color(0xB3000000)], stops: [0, .2, .75, 1], begin: Alignment.topCenter, end: Alignment.bottomCenter),
                ),
              ),
            ),
            zone(Alignment.centerLeft, _prev),
            zone(Alignment.centerRight, _next),
            Positioned(
              left: 10,
              right: 10,
              top: 0,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Column(children: [
                    Row(children: [
                      for (var k = 0; k < _posts.length; k++)
                        Expanded(
                          child: Container(
                            height: 3,
                            margin: const EdgeInsets.symmetric(horizontal: 1.5),
                            decoration: BoxDecoration(color: Colors.white30, borderRadius: BorderRadius.circular(2)),
                            child: AnimatedBuilder(
                              animation: _timer,
                              builder: (_, __) => FractionallySizedBox(
                                alignment: Alignment.centerLeft,
                                widthFactor: k < _i || (k == _i && _isPlayer) ? 1 : (k == _i ? _timer.value : 0),
                                child: const ColoredBox(color: Colors.white),
                              ),
                            ),
                          ),
                        ),
                    ]),
                    const SizedBox(height: 6),
                    Row(children: [
                      Avatar(p.userSeed, name: p.userName, radius: 16),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(widget.highlight.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                          Text('${p.userName} · ${p.time}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                        ]),
                      ),
                      if (widget.isMe)
                        PopupMenuButton<String>(
                          tooltip: tr('More'),
                          icon: const Icon(Icons.more_horiz_rounded, color: Colors.white),
                          onOpened: _timer.stop,
                          onCanceled: _resume,
                          onSelected: _menu,
                          itemBuilder: (_) => [
                            PopupMenuItem(value: 'edit', child: Text(tr('Edit'))),
                            PopupMenuItem(value: 'delete', child: Text(tr('Delete'))),
                          ],
                        ),
                      IconButton(tooltip: tr('Close'), onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close_rounded, color: Colors.white)),
                    ]),
                  ]),
                ),
              ),
            ),
            if (caption.isNotEmpty)
              Positioned(
                left: 16,
                right: 16,
                bottom: 30,
                child: IgnorePointer(
                  child: Text(caption, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600, height: 1.35)),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

Future<bool> confirmDeleteHighlight(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Delete this collection?')),
        content: Text(tr('The posts themselves stay on your profile.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: C.danger), onPressed: () => Navigator.pop(c, true), child: Text(tr('Delete'))),
        ],
      ),
    ) ??
    false;

/// Create or edit a highlight: a title, and your own photos and videos in the order you tap them.
class HighlightEditor extends StatefulWidget {
  final Highlight? edit;

  /// Already chosen when a new highlight starts from a post.
  final Post? start;
  const HighlightEditor({super.key, this.edit, this.start});
  @override
  State<HighlightEditor> createState() => _HighlightEditorState();
}

class _HighlightEditorState extends State<HighlightEditor> {
  late final _title = TextEditingController(text: widget.edit?.title);
  late final List<Post> _picked = [...?widget.edit?.posts, if (widget.start != null) widget.start!];
  List<Post>? _all;
  bool _failed = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = context.read<AppState>();
    try {
      final list = Backend.on ? await ProfileExtrasApi.mediaPosts(s.myKey) : s.myPosts.where((p) => p.imageSeed.isNotEmpty).toList();
      if (!mounted) return;
      final ids = {for (final p in list) p.id};
      setState(() {
        _failed = false;
        _all = [...list, ..._picked.where((p) => !ids.contains(p.id))];
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _toggle(Post p) {
    final at = _picked.indexWhere((x) => x.id == p.id);
    if (at < 0 && _picked.length >= maxHighlightPosts) return toast(context, 'You can add up to 30 photos and videos.');
    setState(() => at < 0 ? _picked.add(p) : _picked.removeAt(at));
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty) return toast(context, 'Give it a name first');
    setState(() => _busy = true);
    final ok = await context.read<AppState>().saveHighlight(id: widget.edit?.id, title: title, posts: _picked);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final s = context.read<AppState>();
    if (!await confirmDeleteHighlight(context) || !mounted) return;
    setState(() => _busy = true);
    final ok = await s.deleteHighlight(widget.edit!);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final all = _all;
    return ScreenScaffold(
      title: tr(widget.edit == null ? 'New collection' : 'Edit collection'),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: TextField(controller: _title, maxLength: 20, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(hintText: tr('Name, like Sajek or Food'))),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Align(alignment: Alignment.centerLeft, child: Text(tr('Choose from your posts. The first one is the cover.'), style: TextStyle(color: C.muted, fontSize: 12.5))),
        ),
        Expanded(
          child: _failed
              ? Center(child: OutlinedButton(onPressed: _load, child: Text(tr('Try again'))))
              : all == null
                  ? const Center(child: CircularProgressIndicator())
                  : all.isEmpty
                      ? const SingleChildScrollView(child: EmptyState(Icons.photo_library_outlined, 'No photos or videos yet', 'Share a post with a photo or video, then feature it here.'))
                      : LayoutBuilder(
                          builder: (context, box) => GridView.builder(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            itemCount: all.length,
                            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: box.maxWidth >= 700 ? 5 : 3, mainAxisSpacing: 4, crossAxisSpacing: 4),
                            itemBuilder: (c, i) => _tile(all[i]),
                          ),
                        ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Row(children: [
              if (widget.edit != null) ...[
                IconButton(tooltip: tr('Delete'), onPressed: _busy ? null : _delete, icon: Icon(Icons.delete_outline_rounded, color: C.danger)),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: PrimaryButton(_busy ? 'Saving...' : 'Save', onPressed: _busy || _picked.isEmpty ? null : _save),
              ),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _tile(Post p) {
    final n = _picked.indexWhere((x) => x.id == p.id) + 1;
    return Semantics(
      button: true,
      selected: n > 0,
      label: tr(p.isVideo ? 'Video' : 'Photo'),
      child: GestureDetector(
        onTap: () => _toggle(p),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Stack(fit: StackFit.expand, children: [
            postThumb(p),
            if (p.isVideo) const Positioned(left: 5, bottom: 5, child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 20)),
            if (n > 0) DecoratedBox(decoration: BoxDecoration(color: const Color(0x55000000), borderRadius: BorderRadius.circular(8), border: Border.all(color: C.glow, width: 3))),
            Positioned(
              right: 6,
              top: 6,
              child: Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(shape: BoxShape.circle, color: n > 0 ? C.glow : const Color(0x66000000), border: Border.all(color: Colors.white, width: 1.5)),
                child: n > 0 ? Text('$n', style: const TextStyle(color: C.onGlow, fontSize: 12, fontWeight: FontWeight.w800)) : null,
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
