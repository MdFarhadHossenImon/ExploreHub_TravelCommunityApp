import 'package:flutter/material.dart';

import '../core/caret.dart';
import '../core/i18n.dart';
import '../core/theme.dart';
import '../data/agencies.dart';
import '../data/backend.dart';
import '../data/models.dart';
import 'common.dart';
import 'social_widgets.dart';

Color safetyColor(double v) => v >= 4 ? const Color(0xFF2EB67D) : (v >= 3 ? C.primary : C.danger);

String safetyWord(double v) => v >= 4.3
    ? 'Very safe'
    : v >= 3.6
        ? 'Safe'
        : v >= 2.8
            ? 'Take care'
            : 'Be careful';

/// How safe a place felt to travelers: overall, for women, and after dark, plus common notes.
class PlaceSafetyCard extends StatefulWidget {
  final Place place;
  const PlaceSafetyCard(this.place, {super.key});
  @override
  State<PlaceSafetyCard> createState() => _PlaceSafetyCardState();
}

class _PlaceSafetyCardState extends State<PlaceSafetyCard> {
  SafetySummary? _s;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!Backend.on) {
      // Demo mode: an example so the card can be seen.
      _s = const SafetySummary(ratings: 18, overall: 4.4, women: 4.1, womenRatings: 9, night: 3.6, tags: ['Busy and public', 'Friendly locals', 'Women travel here alone']);
    } else {
      try {
        _s = await AgencyApi.safety(widget.place.id);
      } catch (_) {}
    }
    if (mounted) setState(() => _loaded = true);
  }

  Future<void> _rate() async {
    if (!Backend.on || Backend.uid == null) return toast(context, 'Sign in to rate safety');
    final saved = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, builder: (_) => _RateSafetySheet(widget.place));
    if (saved == true) _load();
  }

  Widget _bar(String label, double? v, {String? sub}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          SizedBox(width: 108, child: Text(tr(label), style: const TextStyle(fontSize: 12.5))),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(value: v == null ? 0 : v / 5, minHeight: 8, color: v == null ? C.line : safetyColor(v), backgroundColor: C.line),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 70,
            child: Text(v == null ? tr('No data') : '${v.toStringAsFixed(1)}/5${sub ?? ''}',
                textAlign: TextAlign.right, style: TextStyle(fontSize: 12, color: v == null ? C.muted : C.ink, fontWeight: FontWeight.w600)),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final s = _s;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.shield_rounded, color: C.primary, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(tr('How safe is it?'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
          if (s != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: safetyColor(s.overall).withValues(alpha: .15), borderRadius: BorderRadius.circular(20)),
              child: Text(tr(safetyWord(s.overall)), style: TextStyle(color: safetyColor(s.overall), fontWeight: FontWeight.w800, fontSize: 12)),
            ),
        ]),
        const SizedBox(height: 10),
        if (!_loaded)
          const LinearProgressIndicator(minHeight: 2)
        else if (s == null)
          Text(tr('No safety ratings yet. Been here? Tell other travelers how safe it felt.'), style: TextStyle(color: C.muted, fontSize: 13))
        else ...[
          _bar('Overall', s.overall),
          _bar('For women', s.women),
          _bar('After dark', s.night),
          if (s.tags.isNotEmpty) ...[
            const SizedBox(height: 2),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final t in s.tags)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(8), border: Border.all(color: C.line)),
                  child: Text(tr(t), style: const TextStyle(fontSize: 11.5)),
                ),
            ]),
          ],
          const SizedBox(height: 8),
          Text(trf('From {0} travelers. Ratings are personal experience, not an official advisory.', [s.ratings]), style: TextStyle(color: C.muted, fontSize: 11.5)),
        ],
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(onPressed: _rate, icon: const Icon(Icons.rate_review_rounded, size: 18), label: Text(tr('Rate safety'))),
        ),
      ]),
    );
  }
}

class _RateSafetySheet extends StatefulWidget {
  final Place place;
  const _RateSafetySheet(this.place);
  @override
  State<_RateSafetySheet> createState() => _RateSafetySheetState();
}

class _RateSafetySheetState extends State<_RateSafetySheet> {
  int _overall = 0;
  int? _women, _night;
  final _tags = <String>{};
  final _note = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    AgencyApi.mySafety(widget.place.id).then((r) {
      if (r == null || !mounted) return;
      setState(() {
        _overall = (r['overall'] as num?)?.toInt() ?? 0;
        _women = (r['women'] as num?)?.toInt();
        _night = (r['night'] as num?)?.toInt();
        _tags.addAll([for (final t in (r['tags'] as List? ?? const [])) '$t']);
        _note.text = r['note'] as String? ?? '';
      });
    }).catchError((_) {});
  }

  Widget _stars(String label, int? v, ValueChanged<int> set, {String? hint}) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr(label), style: const TextStyle(fontWeight: FontWeight.w600)),
              if (hint != null) Text(tr(hint), style: TextStyle(color: C.muted, fontSize: 11)),
            ]),
          ),
          for (var i = 1; i <= 5; i++)
            InkWell(
              onTap: () => set(i),
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: Icon((v ?? 0) >= i ? Icons.shield_rounded : Icons.shield_outlined, color: (v ?? 0) >= i ? safetyColor(v!.toDouble()) : C.muted, size: 26),
              ),
            ),
        ]),
      );

  Future<void> _save() async {
    if (_overall == 0) return toast(context, 'Rate overall safety first');
    setState(() => _busy = true);
    try {
      await AgencyApi.rateSafety(widget.place.id, overall: _overall, women: _women, night: _night, tags: _tags.toList(), note: _note.text);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(trf('How safe did {0} feel?', [widget.place.name]), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
            const SizedBox(height: 4),
            Text(tr('1 = unsafe, 5 = very safe. Your name is not shown with your rating.'), style: TextStyle(color: C.muted, fontSize: 12)),
            const SizedBox(height: 12),
            _stars('Overall *', _overall, (v) => setState(() => _overall = v)),
            _stars('For women', _women, (v) => setState(() => _women = v), hint: 'Skip if you are not sure'),
            _stars('After dark', _night, (v) => setState(() => _night = v)),
            const SizedBox(height: 10),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final t in safetyTags)
                FilterChip(
                  label: Text(tr(t), style: const TextStyle(fontSize: 12)),
                  selected: _tags.contains(t),
                  onSelected: (v) => setState(() => v ? _tags.add(t) : _tags.remove(t)),
                ),
            ]),
            const SizedBox(height: 10),
            TextField(controller: _note, inputFormatters: multiline, maxLines: 2, maxLength: 500, decoration: InputDecoration(hintText: tr('Anything others should know? (optional)'))),
            const SizedBox(height: 6),
            PrimaryButton(_busy ? 'Saving...' : 'Save rating', icon: Icons.check_rounded, onPressed: _busy ? null : _save),
          ]),
        ),
      );
}
