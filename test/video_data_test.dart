// Videos use little data: the file name carries the shape and still picture, and short videos are downloaded once.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:video_player/video_player.dart';
import 'package:visibility_detector/visibility_detector.dart';
import 'package:explorehub/core/video_link.dart';
import 'package:explorehub/core/video_store.dart';
import 'package:explorehub/core/video_store_io.dart' show videoStoreClient;
import 'package:explorehub/widgets/common.dart';
import 'package:explorehub/widgets/feed_video.dart';
import 'package:explorehub/widgets/video_grid.dart';

const _short = 'https://example.com/u/1_720x1280_4000k.mp4';
const _long = 'https://example.com/u/2_1280x720_20000k.mp4';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the file name tells shape, size and picture', () {
    final v = VideoLink.of(_short)!;
    expect((v.width, v.height, v.bytes, v.keep), (720, 1280, 4000 * 1024, true));
    expect(v.poster, 'https://example.com/u/1_720x1280_4000k.jpg');
    expect(VideoLink.of(_long)!.keep, isFalse);
    expect(VideoLink.of('https://example.com/u/3${VideoLink.suffix(720, 1280, 1500)}.mp4')!.bytes, 2048);
    for (final old in ['https://example.com/u/1795472169440.mp4', 'https://example.com/a.mov', '', 'https://example.com/a_0x0_1k.mp4']) {
      expect(VideoLink.of(old), isNull);
    }
    expect(videoAspect(_long), closeTo(16 / 9, .001));
  });

  group('saved videos', () {
    late Directory tmp;
    var downloads = 0;
    var status = 200;
    setUp(() {
      tmp = Directory.systemTemp.createTempSync('videos');
      downloads = 0;
      status = 200;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (_) async => tmp.path);
      videoStoreClient = () => MockClient((r) async {
            downloads++;
            return http.Response.bytes(Uint8List(10), status);
          });
    });
    tearDown(() {
      videoStoreClient = http.Client.new;
      tmp.deleteSync(recursive: true);
    });

    test('a video is downloaded once, even when asked for twice at the same time', () async {
      final both = await Future.wait([openStoredVideo(_short), openStoredVideo(_short)]);
      expect(both.every((v) => v != null), isTrue);
      expect(await openStoredVideo(_short), isNotNull);
      expect(downloads, 1);
      await dropStoredVideo(_short);
      await openStoredVideo(_short);
      expect(downloads, 2);
    });

    test('a failed download is not kept', () async {
      status = 402;
      expect(await openStoredVideo(_short), isNull);
      status = 200;
      expect(await openStoredVideo(_short), isNotNull);
    });

    test('old videos make room for new ones', () async {
      for (var i = 0; i < maxStoredVideos + 5; i++) {
        await openStoredVideo('https://example.com/u/${i}_720x1280_1k.mp4');
      }
      final left = Directory('${tmp.path}/videos').listSync();
      expect(left.length, maxStoredVideos);
      expect(left.any((f) => f.path.contains('u_${maxStoredVideos + 4}_')), isTrue);
    });
  });

  testWidgets('grids and feeds show the picture without opening the video', (t) async {
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
    final onError = FlutterError.onError; // tests have no network for the pictures
    FlutterError.onError = (d) => d.library == 'image resource service' ? null : onError?.call(d);
    await t.pumpWidget(const MaterialApp(
      home: Column(children: [
        SizedBox(height: 200, child: VideoThumb(_short)),
        SizedBox(height: 200, child: FeedVideo(_long, autoplay: false)),
      ]),
    ));
    await t.pump(const Duration(milliseconds: 100));
    expect([for (final i in t.widgetList<AppImage>(find.byType(AppImage))) i.seed], [VideoLink.of(_short)!.poster, VideoLink.of(_long)!.poster]);
    expect(find.byType(VideoPlayer), findsNothing);
    expect(find.byIcon(Icons.play_circle_fill_rounded), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 60));
    FlutterError.onError = onError;
  });
}
