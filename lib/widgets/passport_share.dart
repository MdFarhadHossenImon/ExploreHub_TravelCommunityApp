import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/env.dart';
import '../core/i18n.dart';
import '../core/save_png_io.dart' if (dart.library.js_interop) '../core/save_png_web.dart';
import '../core/theme.dart';
import 'common.dart';

/// What the shareable passport picture shows.
class PassportCardData {
  final String title, link;
  final List<(String, String)> stats, year; // value, label
  final int yearNumber;
  final List<String> countries;
  final void Function(Canvas canvas, Size size) paintMap;
  const PassportCardData({
    required this.title,
    required this.link,
    required this.stats,
    required this.year,
    required this.yearNumber,
    required this.countries,
    required this.paintMap,
  });
}

/// Opening this link shows the traveler's passport (after signing in).
String passportLink(String? userId) => userId == null ? Env.webUrl : '${Env.webUrl}?passport=$userId';

/// Draws the passport as a 1080 x 1350 picture (Facebook / Instagram portrait size).
/// It is painted directly, not captured from the screen, so it looks the same on every
/// device and in both light and dark mode.
Future<Uint8List> passportPng(PassportCardData d) async {
  const w = 1080.0, h = 1350.0;
  const ink = Color(0xFFF1ECE2), muted = Color(0xFFA9BDB9), accent = C.glow;
  // Make sure the brand font is loaded first, or the picture falls back to a plain one.
  await GoogleFonts.pendingFonts([
    for (final f in const [FontWeight.w500, FontWeight.w600, FontWeight.w700, FontWeight.w800]) GoogleFonts.plusJakartaSans(fontWeight: f),
  ]);
  final rec = ui.PictureRecorder();
  final c = Canvas(rec, const Rect.fromLTWH(0, 0, w, h));

  TextPainter text(String s, double size, FontWeight weight, Color color, {double max = w - 144, TextAlign align = TextAlign.left}) => TextPainter(
        text: TextSpan(
          text: s,
          style: GoogleFonts.plusJakartaSans(fontSize: size, fontWeight: weight, color: color, height: 1.2).copyWith(fontFamilyFallback: const ['NotoSansBengali']),
        ),
        textDirection: TextDirection.ltr,
        textAlign: align,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: max);

  c.drawRect(
    const Rect.fromLTWH(0, 0, w, h),
    Paint()..shader = ui.Gradient.linear(Offset.zero, const Offset(w, h), const [Color(0xFF2E5B55), Color(0xFF172B2A)]),
  );

  text('explorehub', 44, FontWeight.w800, accent).paint(c, const Offset(72, 64));
  text(d.title, 58, FontWeight.w800, ink).paint(c, const Offset(72, 134));

  // Map panel
  const panel = Rect.fromLTWH(48, 240, w - 96, 520);
  c.drawRRect(RRect.fromRectAndRadius(panel, const Radius.circular(36)), Paint()..color = const Color(0xFF1B3130));
  c.save();
  c.translate(panel.left + 24, panel.top + 34);
  d.paintMap(c, const Size(w - 144, (w - 144) / 2.05));
  c.restore();

  void row(List<(String, String)> items, double top, double size) {
    final cell = (w - 96) / items.length;
    for (var i = 0; i < items.length; i++) {
      final v = text(items[i].$1, size, FontWeight.w800, accent, max: cell - 12);
      final l = text(tr(items[i].$2), 26, FontWeight.w500, muted, max: cell - 12);
      final x = 48 + cell * i;
      v.paint(c, Offset(x + (cell - v.width) / 2, top));
      l.paint(c, Offset(x + (cell - l.width) / 2, top + size * 1.3));
    }
  }

  row(d.stats, 800, 64);

  // This year
  const box = Rect.fromLTWH(48, 950, w - 96, 200);
  c.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(32)), Paint()..color = const Color(0x1FFFFFFF));
  text(trf('My {0} in travel', [d.yearNumber]), 32, FontWeight.w700, ink).paint(c, Offset(box.left + 32, box.top + 22));
  row(d.year, box.top + 76, 48);

  // Countries, as many as fit on one line
  var x = 48.0;
  for (final name in d.countries) {
    final t = text(name, 27, FontWeight.w700, accent, max: 420);
    if (x + t.width + 48 > w - 48) break;
    final chip = RRect.fromRectAndRadius(Rect.fromLTWH(x, 1176, t.width + 48, 58), const Radius.circular(29));
    c.drawRRect(
      chip,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
    t.paint(c, Offset(x + 24, 1176 + (58 - t.height) / 2));
    x += t.width + 64;
  }

  final foot = text(tr('Make your own travel passport on ExploreHub'), 28, FontWeight.w600, muted, max: w - 96);
  foot.paint(c, Offset((w - foot.width) / 2, 1272));

  final img = await rec.endRecording().toImage(w.toInt(), h.toInt());
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  if (data == null) throw StateError('no image data');
  return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
}

/// Bottom sheet: preview, download as PNG, share the picture, or share the link.
Future<void> sharePassport(BuildContext context, PassportCardData d, String message) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (_) => _PassportShareSheet(d, message),
    );

class _PassportShareSheet extends StatefulWidget {
  final PassportCardData data;
  final String message;
  const _PassportShareSheet(this.data, this.message);
  @override
  State<_PassportShareSheet> createState() => _PassportShareSheetState();
}

class _PassportShareSheetState extends State<_PassportShareSheet> {
  Uint8List? _png;
  bool _failed = false;

  String get _link => widget.data.link;

  @override
  void initState() {
    super.initState();
    // Made before any button is tapped: browsers only open the share menu straight from a tap.
    passportPng(widget.data).then((b) => mounted ? setState(() => _png = b) : null, onError: (_) => mounted ? setState(() => _failed = true) : null);
  }

  Future<void> _try(Future<void> Function() job, {String? done}) async {
    try {
      await job();
      if (done != null && mounted) toast(context, tr(done));
    } catch (_) {
      if (mounted) toast(context, tr('That did not work on this device. Try another option.'));
    }
  }

  Future<void> _open(String url) => _try(() async {
        if (!await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)) throw StateError('not opened');
      });

  @override
  Widget build(BuildContext context) {
    final png = _png;
    final box = context.findRenderObject() as RenderBox?;
    final origin = box != null && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : null; // iPad needs an anchor
    Widget tile(IconData icon, String title, String sub, VoidCallback? onTap) => ListTile(
          enabled: onTap != null,
          leading: Icon(icon, color: onTap == null ? C.muted : C.primary),
          title: Text(tr(title), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
          subtitle: Text(tr(sub), style: TextStyle(color: C.muted, fontSize: 12)),
          onTap: onTap,
        );
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(12, 18, 12, 12),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(tr('Share travel passport'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
          const SizedBox(height: 14),
          SizedBox(
            height: 260,
            child: AspectRatio(
              aspectRatio: 1080 / 1350,
              child: png != null
                  ? ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.memory(png, fit: BoxFit.cover))
                  : Center(child: _failed ? Text(tr('Could not make the picture. You can still share the link.'), textAlign: TextAlign.center) : const CircularProgressIndicator()),
            ),
          ),
          const SizedBox(height: 10),
          tile(Icons.download_rounded, 'Download PNG', 'Save the picture on this device',
              png == null ? null : () => _try(() => savePng(png, 'explorehub-passport'), done: 'Picture saved')),
          tile(
              Icons.ios_share_rounded,
              'Share picture',
              'Facebook, Instagram, WhatsApp and other apps',
              png == null
                  ? null
                  : () => _try(() => SharePlus.instance.share(ShareParams(
                        files: [XFile.fromData(png, mimeType: 'image/png', name: 'explorehub-passport.png')],
                        fileNameOverrides: const ['explorehub-passport.png'],
                        text: '${widget.message}\n$_link',
                        sharePositionOrigin: origin,
                      )))),
          tile(Icons.facebook_rounded, 'Share link on Facebook', 'Opens Facebook with your link', () => _open('https://www.facebook.com/sharer/sharer.php?u=${Uri.encodeComponent(_link)}')),
          tile(Icons.link_rounded, 'Copy link', 'Paste it anywhere', () => _try(() => Clipboard.setData(ClipboardData(text: _link)), done: 'Link copied')),
        ]),
      ),
    );
  }
}
