import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../core/caret.dart';
import '../core/i18n.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/theme.dart';
import '../data/backend.dart';
import '../widgets/common.dart';

/// Photo type from the first bytes of the file: (extension, MIME type), or null when browsers can't show it.
@visibleForTesting
(String, String)? photoType(Uint8List b) {
  bool at(int i, List<int> sig) => b.length >= i + sig.length && [for (var k = 0; k < sig.length; k++) b[i + k] == sig[k]].every((x) => x);
  if (at(0, const [0xFF, 0xD8, 0xFF])) return ('jpg', 'image/jpeg');
  if (at(0, const [0x89, 0x50, 0x4E, 0x47])) return ('png', 'image/png');
  if (at(0, const [0x47, 0x49, 0x46, 0x38])) return ('gif', 'image/gif');
  if (at(0, const [0x52, 0x49, 0x46, 0x46]) && at(8, const [0x57, 0x45, 0x42, 0x50])) return ('webp', 'image/webp');
  return null;
}

class _Shot {
  final Uint8List bytes;
  final String ext, mime;
  String? path; // set once uploaded, so trying again doesn't upload it twice
  _Shot(this.bytes, this.ext, this.mime);
}

/// Feedback form for people using the app. Answers go to the `app_feedback` table,
/// which feeds the owner's Google Sheet.
class FeedbackScreen extends StatefulWidget {
  const FeedbackScreen({super.key});
  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends State<FeedbackScreen> {
  int _rating = 0;
  String? _ease, _found, _recommend, _bug;
  final Set<String> _features = {};
  final _improve = TextEditingController();
  final _wish = TextEditingController();
  bool _busy = false;
  final _shots = <_Shot>[];
  static const _maxShots = 5;

  @override
  void dispose() {
    _improve.dispose();
    _wish.dispose();
    super.dispose();
  }

  Future<void> _addShots() async {
    final room = _maxShots - _shots.length;
    final List<XFile> files;
    try {
      files = await ImagePicker().pickMultiImage(maxWidth: 1600, imageQuality: 85);
    } catch (e) {
      if (mounted) toast(context, errText(e));
      return;
    }
    String? problem;
    final added = <_Shot>[];
    for (final f in files) {
      if (added.length == room) {
        problem = 'You can add up to 5 photos';
        break;
      }
      final Uint8List bytes;
      try {
        bytes = await f.readAsBytes();
      } catch (_) {
        problem = "This photo can't be used. Pick a JPG or PNG.";
        continue;
      }
      final type = photoType(bytes);
      if (type == null) {
        problem = "This photo can't be used. Pick a JPG or PNG.";
      } else if (bytes.length > 10 * 1024 * 1024) {
        problem = 'Photo is too large. Pick one up to 10 MB.';
      } else {
        added.add(_Shot(bytes, type.$1, type.$2));
      }
    }
    if (!mounted) return;
    setState(() => _shots.addAll(added));
    if (problem != null) toast(context, problem);
  }

  Widget _photos() => Wrap(spacing: 10, runSpacing: 10, children: [
        for (final s in _shots)
          SizedBox(
            width: 92,
            height: 92,
            child: Stack(fit: StackFit.expand, children: [
              ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.memory(s.bytes, fit: BoxFit.cover, gaplessPlayback: true)),
              Positioned(
                right: 0,
                top: 0,
                child: IconButton(
                  tooltip: tr('Remove'),
                  onPressed: _busy ? null : () => setState(() => _shots.remove(s)),
                  style: IconButton.styleFrom(backgroundColor: const Color(0x99000000), minimumSize: const Size(30, 30), padding: EdgeInsets.zero),
                  icon: const Icon(Icons.close_rounded, color: Colors.white, size: 18),
                ),
              ),
            ]),
          ),
        if (_shots.length < _maxShots)
          OutlinedButton(
            onPressed: _busy ? null : _addShots,
            style: OutlinedButton.styleFrom(
              fixedSize: const Size(92, 92),
              padding: const EdgeInsets.all(6),
              foregroundColor: C.primary,
              side: BorderSide(color: C.line),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.add_a_photo_rounded),
              const SizedBox(height: 6),
              Text(tr('Add photo'), textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5)),
            ]),
          ),
      ]);

  static const _easeOpts = ['Very easy', 'Easy', 'Okay', 'Hard to use'];
  static const _featureOpts = ['Feed & posts', 'Stories', 'Explore places', 'Trip planner', 'Messages', 'Meetups', 'Groups', 'Bookings', 'Watch videos'];
  static const _foundOpts = ['A friend', 'Facebook', 'Google search', 'Play Store', 'Other'];
  static const _recommendOpts = ['Yes, definitely', 'Maybe', 'Not yet'];
  static const _bugOpts = ['No problems', 'Yes, small issues', 'Yes, something broke'];

  Widget _q(String title, {String? hint}) => Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr(title), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          if (hint != null) Text(tr(hint), style: TextStyle(color: C.muted, fontSize: 12)),
        ]),
      );

  Widget _single(List<String> opts, String? value, void Function(String) set) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final o in opts)
          ChoiceChip(
            label: Text(tr(o)),
            selected: value == o,
            showCheckmark: false,
            selectedColor: C.primary,
            labelStyle: TextStyle(color: value == o ? C.on : C.ink, fontSize: 13),
            onSelected: (_) => setState(() => set(o)),
          ),
      ]);

  Future<void> _submit() async {
    if (_rating == 0) return toast(context, tr('Please give a star rating'));
    if (_improve.text.trim().length < 3) return toast(context, tr('Tell us at least one thing to improve'));
    if (!Backend.on) {
      toast(context, tr('Thanks! Feedback is saved in the live app.'));
      Navigator.pop(context);
      return;
    }
    setState(() => _busy = true);
    try {
      for (final s in _shots) {
        s.path ??= await Backend.uploadFeedbackPhoto(s.bytes, s.ext, s.mime);
      }
      await Supabase.instance.client.from('app_feedback').insert({
        'rating': _rating,
        'ease': _ease,
        'features': _features.toList(),
        'found_via': _found,
        'recommend': _recommend,
        'had_bug': _bug,
        'improve': _improve.text.trim(),
        'wish': _wish.text.trim().isEmpty ? null : _wish.text.trim(),
        if (_shots.isNotEmpty) 'photos': [for (final s in _shots) s.path],
        'platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
      });
      if (!mounted) return;
      await showDialog(
        context: context,
        builder: (c) => AlertDialog(
          icon: Icon(Icons.favorite_rounded, color: C.primary, size: 40),
          title: Text(tr('Thank you!')),
          content: Text(tr('Your feedback helps make ExploreHub better for every traveler.')),
          actions: [FilledButton(onPressed: () => Navigator.pop(c), child: Text(tr('Done')))],
        ),
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => ScreenScaffold(
        title: tr('Give feedback'),
        bottom: PrimaryButton(_busy ? 'Sending...' : 'Send feedback', icon: Icons.send_rounded, onPressed: _busy ? null : _submit),
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
          Text(tr('Help us build the best app for travelers. It takes about a minute.'), style: TextStyle(color: C.muted, height: 1.4)),
          _q('How do you rate ExploreHub overall?'),
          Row(children: [
            for (var i = 1; i <= 5; i++)
              IconButton(
                iconSize: 36,
                onPressed: () => setState(() => _rating = i),
                icon: Icon(i <= _rating ? Icons.star_rounded : Icons.star_outline_rounded, color: C.primary),
              ),
          ]),
          _q('How easy is the app to use?'),
          _single(_easeOpts, _ease, (v) => _ease = v),
          _q('Which features do you use most?', hint: 'Pick all that apply'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final f in _featureOpts)
              FilterChip(
                label: Text(tr(f)),
                selected: _features.contains(f),
                onSelected: (v) => setState(() => v ? _features.add(f) : _features.remove(f)),
              ),
          ]),
          _q('How did you find ExploreHub?'),
          _single(_foundOpts, _found, (v) => _found = v),
          _q('Would you recommend it to a traveler friend?'),
          _single(_recommendOpts, _recommend, (v) => _recommend = v),
          _q('Did anything break or feel buggy?'),
          _single(_bugOpts, _bug, (v) => _bug = v),
          _q('Things to improve *', hint: 'Describe what should be better, what confused you, or what went wrong.'),
          TextField(controller: _improve, inputFormatters: multiline, maxLines: 6, maxLength: 4000, decoration: InputDecoration(hintText: tr('e.g. The trip planner should let me add hotel links...'))),
          _q('Screenshots or photos', hint: 'Optional, up to 5. Only you and the ExploreHub team can see them.'),
          _photos(),
          _q('Anything you wish the app had?', hint: 'Optional'),
          TextField(controller: _wish, inputFormatters: multiline, maxLines: 3, maxLength: 1000, decoration: InputDecoration(hintText: tr('Your dream travel feature'))),
        ]),
      );
}
