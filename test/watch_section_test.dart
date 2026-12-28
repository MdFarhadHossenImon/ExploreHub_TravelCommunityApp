// Watch: reachable from the phone bottom bar, videos stop when you leave it, reels can be shared.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:visibility_detector/visibility_detector.dart';
import 'package:explorehub/core/env.dart';
import 'package:explorehub/data/models.dart';
import 'package:explorehub/screens/shell.dart';
import 'package:explorehub/screens/watch.dart';
import 'package:explorehub/state/app_state.dart';
import 'package:explorehub/state/social_state.dart';
import 'package:explorehub/widgets/feed_video.dart';
import 'package:explorehub/widgets/share_post.dart';

Post _reel({String audience = 'public'}) =>
    Post(id: 'r1', userName: 'Asha', userSeed: '', caption: 'Boat ride', imageSeed: 'https://example.com/r.mp4', time: '', isVideo: true, audience: audience);

Widget _app(Widget home) => MultiProvider(
      providers: [ChangeNotifierProvider(create: (_) => AppState()), ChangeNotifierProvider(create: (_) => SocialState())],
      child: MaterialApp(navigatorKey: navKey, scaffoldMessengerKey: messengerKey, home: home),
    );

void main() {
  setUp(() => VisibilityDetectorController.instance.updateInterval = Duration.zero);

  testWidgets('the phone bottom bar opens Watch', (t) async {
    t.view.physicalSize = const Size(320, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    addTearDown(() => shellTab.value = 0);
    // Tests have no network, so the demo photos on the other tabs can't load.
    final onError = FlutterError.onError;
    FlutterError.onError = (d) => d.library == 'image resource service' ? null : onError?.call(d);
    addTearDown(() => FlutterError.onError = onError);
    await t.pumpWidget(_app(const Shell()));
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(find.byIcon(Icons.smart_display_outlined).last);
    await t.pump();
    expect(shellTab.value, 2);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 60));
    FlutterError.onError = onError;
  });

  testWidgets('on phones Trips opens from Menu, and Back returns to Menu', (t) async {
    t.view.physicalSize = const Size(320, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    addTearDown(() => shellTab.value = 0);
    final onError = FlutterError.onError;
    // The test font is wider than the app's, so menu labels wrap; responsive_test checks overflow with the real fonts.
    FlutterError.onError =
        (d) => d.library == 'image resource service' || d.exceptionAsString().contains('overflowed') ? null : onError?.call(d);
    addTearDown(() => FlutterError.onError = onError);
    await t.pumpWidget(_app(const Shell()));
    await t.pump(const Duration(milliseconds: 100));

    // Left to right: Home, Explore, create post, Watch, Menu. No Trips tab.
    final xs = [Icons.home_rounded, Icons.explore_outlined, Icons.add_rounded, Icons.smart_display_outlined, Icons.menu_rounded]
        .map((i) => t.getCenter(find.byIcon(i).last).dx)
        .toList();
    expect(xs, [...xs]..sort());
    expect(find.byIcon(Icons.map_outlined), findsNothing);

    await t.tap(find.byIcon(Icons.menu_rounded).last);
    await t.pump();
    await t.tap(find.text('Trip planner'));
    await t.pump();
    expect(shellTab.value, 3);
    await t.tap(find.byType(BackButton));
    await t.pump();
    expect(shellTab.value, 4);

    await t.tap(find.text('Trip planner'));
    await t.pump();
    await t.binding.handlePopRoute(); // Android's Back button
    await t.pump();
    expect(shellTab.value, 4);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 60));
    FlutterError.onError = onError;
  });

  testWidgets('a video stops when its tab is hidden or covered, and resumes after', (t) async {
    final tab = ValueNotifier(0);
    await t.pumpWidget(_app(Scaffold(
      body: ValueListenableBuilder<int>(
        valueListenable: tab,
        builder: (_, i, __) => IndexedStack(index: i, children: [
          TickerMode(enabled: i == 0, child: const FeedVideo('https://example.com/a.mp4')),
          TickerMode(enabled: i == 1, child: const Text('other')),
        ]),
      ),
    )));
    await t.pump(const Duration(milliseconds: 100));
    expect(debugActiveFeedVideos(), 1);
    tab.value = 1;
    await t.pump();
    await t.pump();
    expect(debugActiveFeedVideos(), 0);
    tab.value = 0;
    await t.pump();
    await t.pump();
    expect(debugActiveFeedVideos(), 1);

    navKey.currentState!.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('on top'))));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.pump();
    expect(debugActiveFeedVideos(), 0);
    navKey.currentState!.pop();
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.pump();
    expect(debugActiveFeedVideos(), 1);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 60));
  });

  testWidgets('a reel can be shared in and outside the app', (t) async {
    t.view.physicalSize = const Size(360, 740);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(_app(WatchScreen(reels: [_reel()])));
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(find.byIcon(Icons.near_me_outlined));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    for (final label in ['Share to my feed', 'WhatsApp', 'Facebook', 'Copy link', 'More apps']) {
      expect(find.text(label), findsOneWidget);
    }
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 60));
  });

  testWidgets('a reel that is not public is not shared', (t) async {
    await t.pumpWidget(_app(WatchScreen(reels: [_reel(audience: 'buddies')])));
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(find.byIcon(Icons.near_me_outlined));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('WhatsApp'), findsNothing);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 60));
  });

  test('the shared words end with a link to the post', () {
    expect(shareText(_reel()), 'Asha on ExploreHub: "Boat ride" ${Env.webUrl}?post=r1');
  });
}
