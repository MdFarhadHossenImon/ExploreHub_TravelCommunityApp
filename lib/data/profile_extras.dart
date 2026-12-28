import 'package:supabase_flutter/supabase_flutter.dart';

import 'models.dart';

/// How many posts someone can pin to the top of their profile.
const maxPins = 3;

/// How many photos and videos fit in one highlight.
const maxHighlightPosts = 30;

/// One circle in the Featured section: a titled set of someone's photo and video posts.
class Highlight {
  final String id, title;
  final List<Post> posts;
  const Highlight(this.id, this.title, this.posts);
}

/// What a traveler chose to show first on their profile.
class ProfileExtras {
  final List<Post> pinned;
  final List<Highlight> highlights;
  const ProfileExtras({this.pinned = const [], this.highlights = const []});

  bool isPinned(Post p) => pinned.any((x) => x.id == p.id);

  /// [list] with the pinned posts first. Pinned posts too old to be in [list] are added.
  List<Post> pinnedFirst(List<Post> list) {
    final byId = {for (final p in list) p.id: p};
    return [
      for (final p in pinned) byId[p.id] ?? p,
      ...list.where((p) => !isPinned(p)),
    ];
  }

  /// Without a post that was just deleted.
  ProfileExtras without(String postId) => ProfileExtras(
        pinned: pinned.where((p) => p.id != postId).toList(),
        highlights: [
          for (final h in highlights)
            if (h.posts.any((p) => p.id != postId)) Highlight(h.id, h.title, h.posts.where((p) => p.id != postId).toList()),
        ],
      );
}

/// Reads and writes pins and highlights (tables in supabase/profile_pins_featured.sql).
class ProfileExtrasApi {
  static SupabaseClient get _c => Supabase.instance.client;

  static Future<ProfileExtras> load(String userId) async {
    final (pins, rows) = await (
      _c.from('profile_pins').select('post_id').eq('user_id', userId).order('pinned_at', ascending: false),
      _c.from('profile_highlights').select('id, title, profile_highlight_items(post_id, position)').eq('user_id', userId).order('created_at', ascending: false),
    ).wait;
    List<String> items(Map<String, dynamic> h) {
      final l = List<Map<String, dynamic>>.from(h['profile_highlight_items'] as List)..sort((a, b) => (a['position'] as int).compareTo(b['position'] as int));
      return [for (final i in l) i['post_id'] as String];
    }

    final ids = {for (final p in pins) p['post_id'] as String, for (final h in rows) ...items(h)}.toList();
    final byId = <String, Post>{};
    // In parts, so a profile with many highlights doesn't build a web address that is too long.
    final parts = await Future.wait([
      for (var i = 0; i < ids.length; i += 100) _c.from('posts_feed').select().inFilter('id', ids.sublist(i, i + 100 > ids.length ? ids.length : i + 100)),
    ]);
    for (final r in parts.expand((x) => x)) {
      byId[r['id'] as String] = Post.fromRow(r);
    }
    List<Post> found(Iterable<String> l) => [for (final id in l) if (byId[id] != null) byId[id]!];
    return ProfileExtras(
      pinned: found(pins.map((p) => p['post_id'] as String)),
      highlights: [
        for (final h in rows)
          if (found(items(h)) case final posts when posts.isNotEmpty) Highlight(h['id'] as String, h['title'] as String, posts),
      ],
    );
  }

  /// Everything [userId] has shared with a photo or video, newest first (to choose highlights from).
  static Future<List<Post>> mediaPosts(String userId) async {
    final rows = await _c.from('posts_feed').select().eq('user_id', userId).isFilter('group_id', null).neq('media_url', '').order('created_at', ascending: false).limit(300);
    return rows.map<Post>((r) => Post.fromRow(r)).toList();
  }

  static Future<void> setPin(String postId, bool on) async {
    if (on) {
      await _c.from('profile_pins').insert({'post_id': postId});
    } else {
      await _c.from('profile_pins').delete().eq('post_id', postId);
    }
  }

  /// Creates a highlight, or updates the one with [id].
  static Future<String> saveHighlight(String? id, String title, List<String> postIds) async =>
      await _c.rpc('save_highlight', params: {'p_id': id, 'p_title': title, 'p_posts': postIds}) as String;

  static Future<void> deleteHighlight(String id) => _c.from('profile_highlights').delete().eq('id', id);
}

/// Demo mode samples, so the section has something in it without a backend.
ProfileExtras demoExtras(String name, String seed, List<Post> theirs) {
  Post shot(String id, String image, String caption, String placeId) =>
      Post(id: 'demo-$seed-$id', userName: name, userSeed: seed, imageSeed: image, caption: caption, placeId: placeId, time: '3w', likes: 96);
  return ProfileExtras(
    pinned: theirs.take(1).toList(),
    highlights: [
      Highlight('demo-$seed-hills', 'Hills', [
        shot('1', '$seed-hills-1', 'First light over the valley.', 'sajek'),
        shot('2', '$seed-hills-2', 'The road up was half the fun.', 'sajek'),
      ]),
      Highlight('demo-$seed-water', 'On the water', [
        shot('3', '$seed-water-1', 'A slow morning on the lake.', 'kaptai'),
        ...theirs.where((p) => p.imageSeed.isNotEmpty),
      ]),
    ],
  );
}
