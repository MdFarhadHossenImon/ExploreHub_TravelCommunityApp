// Profile videos show as tall 9:16 tiles with a view count, and tapping one opens the player on that video.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:visibility_detector/visibility_detector.dart';
import 'package:explorehub/data/models.dart';
import 'package:explorehub/screens/watch.dart';
import 'package:explorehub/state/app_state.dart';
import 'package:explorehub/widgets/video_grid.dart';

void main() {
  testWidgets('video grid', (t) async {
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
    final videos = [
      for (var i = 0; i < 4; i++) Post(id: 'v$i', userName: 'A', userSeed: '', caption: 'Clip $i', imageSeed: 'https://example.com/$i.mp4', time: '', isVideo: true, likes: i * 100),
    ];
    await t.pumpWidget(ChangeNotifierProvider(
      create: (_) => AppState(),
      child: MaterialApp(home: Scaffold(body: SingleChildScrollView(child: VideoGrid(videos)))),
    ));
    await t.pump(const Duration(milliseconds: 100));
    final size = t.getSize(find.byType(VideoTile).first);
    expect(size.width / size.height, closeTo(9 / 16, .01));
    expect(find.text('0'), findsOneWidget);
    expect(find.text('1.4K'), findsOneWidget);

    await t.tap(find.byType(VideoTile).at(2));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    final watch = t.widget<WatchScreen>(find.byType(WatchScreen));
    expect((watch.initial, watch.reels!.length), (2, 4));
    expect(find.text('Clip 2'), findsOneWidget);

    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 60));
  });
}
