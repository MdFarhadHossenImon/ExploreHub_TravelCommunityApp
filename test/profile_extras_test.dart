// Pinning posts, and the Featured section: create, view, edit and delete a highlight.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:visibility_detector/visibility_detector.dart';
import 'package:explorehub/data/models.dart';
import 'package:explorehub/data/profile_extras.dart';
import 'package:explorehub/data/social.dart';
import 'package:explorehub/screens/traveler_profile.dart';
import 'package:explorehub/state/app_state.dart';
import 'package:explorehub/state/social_state.dart';
import 'package:explorehub/widgets/featured.dart';
import 'package:explorehub/widgets/video_grid.dart';

Post post(String id, {bool video = false}) => Post(id: id, userName: 'Emmie Watson', userSeed: 'me', caption: 'Post $id', imageSeed: 'seed-$id', time: '', isVideo: video);

void main() {
  test('pinned posts come first, newest pin on top, and stop at three', () async {
    final s = AppState();
    final all = [for (final id in 'abcde'.split('')) post(id)];
    for (final p in [all[1], all[3], all[4]]) {
      expect(await s.togglePin(p), isTrue);
    }
    expect(await s.togglePin(all[0]), isFalse);
    expect(s.extrasOf(meId).pinnedFirst(all).map((p) => p.id).join(), 'edbac');
    expect(await s.togglePin(all[3]), isTrue);
    expect(s.extrasOf(meId).pinnedFirst(all).map((p) => p.id).join(), 'ebacd');
    // A pinned post older than the loaded list still shows.
    expect(s.extrasOf(meId).pinnedFirst([all[0]]).map((p) => p.id).join(), 'eba');
  });

  test('a deleted post leaves the pins and highlights', () async {
    final s = AppState();
    final a = post('a'), b = post('b');
    s.posts.addAll([a, b]);
    await s.togglePin(a);
    await s.saveHighlight(title: 'Both', posts: [a, b]);
    await s.saveHighlight(title: 'Only a', posts: [a]);
    await s.deletePost(a);
    expect(s.extrasOf(meId).pinned, isEmpty);
    expect(s.extrasOf(meId).highlights.map((h) => '${h.title}:${h.posts.length}'), ['Both:1']);
  });

  testWidgets('my profile: pin a video, then create, open and delete a highlight', (t) async {
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
    t.view.physicalSize = const Size(420, 2600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    // Sample photos can't load in tests; only that error is ignored.
    final old = FlutterError.onError;
    FlutterError.onError = (d) => d.exception is NetworkImageLoadException ? null : old?.call(d);
    addTearDown(() => FlutterError.onError = old);
    final s = AppState()..posts.insertAll(0, [post('v1', video: true), post('v2', video: true)]);
    await s.loadExtras(meId, demo: () => const ProfileExtras());
    Future<void> settle() async {
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
    }

    const meCard = Traveler(id: meId, name: 'Emmie Watson', seed: 'me', handle: 'emmie', home: 'Dhaka', bio: '', countries: []);
    await t.pumpWidget(MultiProvider(
      providers: [ChangeNotifierProvider.value(value: s), ChangeNotifierProvider(create: (_) => SocialState())],
      child: const MaterialApp(home: TravelerProfileScreen(traveler: meCard)),
    ));
    await settle();

    // Videos tab: the ⋮ button on the second video pins it to the front.
    expect(t.widget<VideoTile>(find.byType(VideoTile).first).post.id, 'v1');
    await t.tap(find.descendant(of: find.byType(VideoTile).at(1), matching: find.byIcon(Icons.more_vert_rounded)));
    await settle();
    await t.tap(find.text('Pin to profile'));
    await settle();
    final first = t.widget<VideoTile>(find.byType(VideoTile).first);
    expect((first.post.id, first.pinned), ('v2', true));

    await t.pump(const Duration(seconds: 5)); // let the "Pinned" message go away, it floats over Save
    await settle();

    // New highlight from two posts, in the order they were tapped.
    await t.tap(find.text('New').last);
    await settle();
    await t.enterText(find.byType(TextField), 'Hills');
    final tiles = find.descendant(of: find.byType(GridView), matching: find.byType(GestureDetector));
    await t.tap(tiles.at(1));
    await t.tap(tiles.at(0));
    await t.pump();
    await t.tap(find.text('Save'));
    await settle();
    expect(s.extrasOf(meId).highlights.single.posts.map((p) => p.id), ['v2', 'v1']);

    // It plays both and closes by itself.
    await t.tap(find.text('Hills'));
    await settle();
    expect(find.text('Post v2'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    await settle();
    expect(find.text('Post v1'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    await settle();
    expect(find.byType(HighlightViewer), findsNothing);

    await t.tap(find.text('Hills'));
    await settle();
    await t.tap(find.byIcon(Icons.more_horiz_rounded).last);
    await settle();
    await t.tap(find.text('Delete'));
    await settle();
    await t.tap(find.widgetWithText(FilledButton, 'Delete'));
    await settle();
    expect(find.byType(HighlightViewer), findsNothing);
    expect(s.extrasOf(meId).highlights, isEmpty);

    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 30));
    FlutterError.onError = old;
  });
}
