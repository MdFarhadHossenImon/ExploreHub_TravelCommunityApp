// Two feed videos fully on screen: only one may be "active" (allowed to play).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:visibility_detector/visibility_detector.dart';
import 'package:explorehub/widgets/feed_video.dart';

void main() {
  testWidgets('only one feed video is active at a time', (t) async {
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
    await t.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: Column(children: [
          SizedBox(height: 200, child: FeedVideo('https://example.com/a.mp4', key: ValueKey('a'))),
          SizedBox(height: 200, child: FeedVideo('https://example.com/b.mp4', key: ValueKey('b'))),
        ]),
      ),
    ));
    await t.pump(const Duration(milliseconds: 100));
    expect(debugActiveFeedVideos(), 1);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 25));
  });
}
