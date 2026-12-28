import 'package:flutter/foundation.dart';

import '../core/env.dart' show say;
import '../core/i18n.dart';
import '../data/backend.dart';
import '../data/models.dart';
import '../data/profile_extras.dart';
import '../data/social.dart' show meId;

/// Pinned posts and Featured highlights, for your own profile and the ones you open.
mixin ProfileExtrasState on ChangeNotifier {
  final Map<String, ProfileExtras> _extras = {};

  /// The signed-in person's key: their user id, or 'me' in demo mode.
  String get myKey => Backend.uid ?? meId;

  /// Pins and highlights of one traveler ([key] is a user id, or [meId] for yourself). Empty until loaded.
  ProfileExtras extrasOf(String key) => _extras[key == meId ? myKey : key] ?? const ProfileExtras();
  bool isPinned(Post p) => extrasOf(meId).isPinned(p);

  void _set(String key, ProfileExtras e) {
    _extras[key] = e;
    notifyListeners();
  }

  /// [demo] fills the profile in demo mode, once.
  Future<void> loadExtras(String key, {ProfileExtras Function()? demo}) async {
    final k = key == meId ? myKey : key;
    if (!Backend.on) {
      if (demo != null) _extras.putIfAbsent(k, demo);
      return;
    }
    try {
      _set(k, await ProfileExtrasApi.load(k));
    } catch (_) {} // offline: the profile simply shows without them
  }

  /// Pins a post to the top of your profile, or unpins it. Returns true when it worked.
  Future<bool> togglePin(Post p) async {
    final key = myKey;
    final before = extrasOf(key);
    final on = !before.isPinned(p);
    if (on && before.pinned.length >= maxPins) {
      say(tr('You can pin up to 3 posts. Unpin one first.'));
      return false;
    }
    List<Post> pins(ProfileExtras e) => [if (on) p, ...e.pinned.where((x) => x.id != p.id)];
    _set(key, ProfileExtras(pinned: pins(before), highlights: before.highlights));
    if (!Backend.on) return true;
    try {
      await ProfileExtrasApi.setPin(p.id, on);
      return true;
    } catch (e) {
      _set(key, ProfileExtras(pinned: before.pinned, highlights: extrasOf(key).highlights));
      say(tr(errText(e)));
      return false;
    }
  }

  /// Creates a highlight, or updates the one with [id].
  Future<bool> saveHighlight({String? id, required String title, required List<Post> posts}) async {
    final key = myKey;
    try {
      final saved = Backend.on ? await ProfileExtrasApi.saveHighlight(id, title, [for (final p in posts) p.id]) : id ?? 'h${DateTime.now().microsecondsSinceEpoch}';
      final h = Highlight(saved, title, List.of(posts));
      final e = extrasOf(key);
      _set(key, ProfileExtras(pinned: e.pinned, highlights: id == null ? [h, ...e.highlights] : [for (final x in e.highlights) x.id == id ? h : x]));
      return true;
    } catch (e) {
      say(tr(errText(e)));
      return false;
    }
  }

  Future<bool> deleteHighlight(Highlight h) async {
    final key = myKey;
    try {
      if (Backend.on) await ProfileExtrasApi.deleteHighlight(h.id);
      final e = extrasOf(key);
      _set(key, ProfileExtras(pinned: e.pinned, highlights: e.highlights.where((x) => x.id != h.id).toList()));
      return true;
    } catch (e) {
      say(tr(errText(e)));
      return false;
    }
  }

  /// Call after one of your posts is deleted (the database removes it from pins and highlights itself).
  @protected
  void forgetPost(String postId) => _extras[myKey] = extrasOf(meId).without(postId);

  @protected
  void clearExtras() => _extras.clear();
}
