import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/i18n.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/social_widgets.dart';
import 'translator.dart';

class PhraseLang {
  final String code, name, bn, tts;
  final List<String> countries;
  final List<(String, String)> rows; // native, pronunciation
  const PhraseLang(this.code, this.name, this.bn, this.tts, this.countries, this.rows);
}

class Phrasebook {
  static List<Map<String, dynamic>> phrases = [];
  static List<PhraseLang> langs = [];

  static Future<void> load() async {
    if (langs.isNotEmpty) return;
    final d = jsonDecode(await rootBundle.loadString('assets/phrasebook.json')) as Map<String, dynamic>;
    phrases = List<Map<String, dynamic>>.from(d['phrases'] as List);
    langs = [
      for (final e in (d['languages'] as Map<String, dynamic>).entries)
        PhraseLang(
          e.key,
          e.value['name'] as String,
          e.value['bn'] as String,
          e.value['tts'] as String,
          List<String>.from(e.value['countries'] as List),
          [for (final r in e.value['rows'] as List) ((r as List)[0] as String, r[1] as String)],
        ),
    ];
  }

  /// The language to show for a country, if the phrasebook has one.
  static PhraseLang? forCountry(String country) {
    final c = country.toLowerCase();
    for (final l in langs) {
      if (l.countries.any((x) => x.toLowerCase() == c)) return l;
    }
    return null;
  }
}

/// Useful phrases in the local language, with pronunciation and a play button.
class PhrasebookScreen extends StatefulWidget {
  final String? country;
  const PhrasebookScreen({super.key, this.country});
  @override
  State<PhrasebookScreen> createState() => _PhrasebookScreenState();
}

class _PhrasebookScreenState extends State<PhrasebookScreen> {
  PhraseLang? _lang;
  final _tts = FlutterTts();
  int? _playing;
  bool _ready = false;
  String _cat = 'all';
  String _q = '';
  Set<String> _saved = {}; // English text of starred phrases

  Future<void> _loadSaved() async {
    try {
      final p = await SharedPreferences.getInstance();
      if (mounted) setState(() => _saved = (p.getStringList('phrase_saved') ?? const []).toSet());
    } catch (_) {}
  }

  Future<void> _toggleSave(String key) async {
    setState(() => _saved.contains(key) ? _saved.remove(key) : _saved.add(key));
    try {
      await (await SharedPreferences.getInstance()).setStringList('phrase_saved', _saved.toList());
    } catch (_) {}
  }

  /// Full screen, big letters: hand the phone to a local to read.
  void _show(int i) {
    final l = _lang!;
    final mine = isBangla ? Phrasebook.phrases[i]['bn'] as String : Phrasebook.phrases[i]['en'] as String;
    Navigator.of(context).push(MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (c) => Scaffold(
        backgroundColor: C.card,
        appBar: AppBar(backgroundColor: C.card, title: Text(isBangla ? l.bn : l.name)),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(l.rows[i].$1, textAlign: TextAlign.center, style: const TextStyle(color: C.ink, fontSize: 44, fontWeight: FontWeight.w800, height: 1.25)),
                const SizedBox(height: 16),
                Text(l.rows[i].$2, textAlign: TextAlign.center, style: const TextStyle(color: C.primary, fontStyle: FontStyle.italic, fontSize: 18)),
                const SizedBox(height: 8),
                Text(mine, textAlign: TextAlign.center, style: const TextStyle(color: C.muted, fontSize: 16)),
                const SizedBox(height: 24),
                FilledButton.icon(onPressed: () => _say(i, l.rows[i].$1), icon: const Icon(Icons.volume_up_rounded), label: Text(tr('Listen'))),
              ]),
            ),
          ),
        ),
      ),
    ));
  }

  @override
  void initState() {
    super.initState();
    Phrasebook.load().then((_) {
      if (!mounted) return;
      setState(() {
        _ready = true;
        _lang = (widget.country == null ? null : Phrasebook.forCountry(widget.country!)) ?? Phrasebook.langs.firstWhere((l) => l.code == 'hi');
      });
    });
    _loadSaved();
    _tts.setCompletionHandler(() => mounted ? setState(() => _playing = null) : null);
    _tts.setErrorHandler((_) => mounted ? setState(() => _playing = null) : null);
  }

  @override
  void dispose() {
    _tts.stop();
    super.dispose();
  }

  Future<void> _say(int i, String text) async {
    setState(() => _playing = i);
    try {
      await _tts.stop();
      await _tts.setLanguage(_lang!.tts);
      await _tts.setSpeechRate(0.42);
      await _tts.speak(text);
    } catch (_) {
      if (mounted) {
        setState(() => _playing = null);
        toast(context, tr('This phone has no voice for this language. Read the pronunciation instead.'));
      }
    }
  }

  Future<void> _pick() async {
    final l = await showModalBottomSheet<PhraseLang>(
      context: context,
      isScrollControlled: true,
      builder: (c) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .7,
        builder: (c, sc) => ListView(controller: sc, children: [
          ListTile(title: Text(tr('Choose language'), style: const TextStyle(fontWeight: FontWeight.w800))),
          for (final l in [...Phrasebook.langs]..sort((a, b) => a.name.compareTo(b.name)))
            ListTile(
              title: Text(isBangla ? l.bn : l.name),
              subtitle:
                  Text(l.countries.take(4).join(', '), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.muted, fontSize: 12)),
              trailing: l == _lang ? const Icon(Icons.check_rounded, color: C.primary) : null,
              onTap: () => Navigator.pop(c, l),
            ),
        ]),
      ),
    );
    if (l != null) setState(() => _lang = l);
  }

  @override
  Widget build(BuildContext context) {
    final l = _lang;
    const cats = ['all', 'saved', 'basics', 'getting around', 'hotel', 'food', 'shopping', 'emergency'];
    const catLabel = {
      'all': 'All',
      'saved': 'Saved',
      'basics': 'Basics',
      'getting around': 'Getting around',
      'hotel': 'Hotel',
      'food': 'Food',
      'shopping': 'Shopping',
      'emergency': 'Emergency'
    };
    final q = _q.trim().toLowerCase();
    final shown = l == null
        ? <int>[]
        : [
            for (var i = 0; i < Phrasebook.phrases.length; i++)
              if ((_cat == 'all' || (_cat == 'saved' ? _saved.contains(Phrasebook.phrases[i]['en']) : Phrasebook.phrases[i]['cat'] == _cat)) &&
                  (q.isEmpty || '${Phrasebook.phrases[i]['en']} ${Phrasebook.phrases[i]['bn']} ${l.rows[i].$1} ${l.rows[i].$2}'.toLowerCase().contains(q)))
                i
          ];
    return ScreenScaffold(
      title: tr('Phrasebook'),
      actions: [
        IconButton(
          tooltip: tr('Voice translator'),
          onPressed: () => go(context, TranslatorScreen(country: widget.country)),
          icon: const Icon(Icons.g_translate_rounded),
        ),
        const SizedBox(width: 8),
      ],
      body: !_ready || l == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(16), children: [
              InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: _pick,
                child: Panel(
                  child: Row(children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(color: C.tint, borderRadius: BorderRadius.circular(12)),
                      child: const Icon(Icons.translate_rounded, color: C.primary),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(isBangla ? l.bn : l.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                        Text(trf('Spoken in {0}', [l.countries.take(3).join(', ')]),
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.muted, fontSize: 12)),
                      ]),
                    ),
                    Text(tr('Change'), style: const TextStyle(color: C.primary, fontWeight: FontWeight.w700)),
                  ]),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                onChanged: (v) => setState(() => _q = v),
                decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search_rounded), hintText: trf('Search {0} phrases', [Phrasebook.phrases.length]), isDense: true),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 38,
                child: ListView(scrollDirection: Axis.horizontal, children: [
                  for (final c in cats)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        avatar: c == 'saved' ? Icon(Icons.star_rounded, size: 16, color: _cat == c ? null : const Color(0xFFE9B872)) : null,
                        label: Text(c == 'saved' && _saved.isNotEmpty ? '${tr(catLabel[c]!)} (${_saved.length})' : tr(catLabel[c]!)),
                        selected: _cat == c,
                        onSelected: (_) => setState(() => _cat = c),
                      ),
                    ),
                ]),
              ),
              const SizedBox(height: 8),
              if (shown.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    tr(_cat == 'saved' && q.isEmpty
                        ? 'Tap the star on a phrase to keep it here.'
                        : 'No phrase found. Try the voice translator for anything else.'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: C.muted),
                  ),
                ),
              for (final i in shown)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
                  decoration: BoxDecoration(
                    color: Phrasebook.phrases[i]['cat'] == 'emergency' ? const Color(0x22E5484D) : C.card,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: C.line),
                  ),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        // The phrase in the traveler's own language comes first and largest,
                        // then the local-language version and how to say it, smaller.
                        Text(isBangla ? Phrasebook.phrases[i]['bn'] as String : Phrasebook.phrases[i]['en'] as String,
                            style: const TextStyle(color: C.ink, fontWeight: FontWeight.w800, fontSize: 18)),
                        const SizedBox(height: 4),
                        SelectableText(l.rows[i].$1, style: const TextStyle(color: C.muted, fontWeight: FontWeight.w600, fontSize: 13.5)),
                        const SizedBox(height: 2),
                        Text(l.rows[i].$2, style: const TextStyle(color: C.primary, fontStyle: FontStyle.italic, fontSize: 12.5)),
                      ]),
                    ),
                    Column(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(
                        tooltip: tr('Listen'),
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _say(i, l.rows[i].$1),
                        icon: Icon(_playing == i ? Icons.graphic_eq_rounded : Icons.volume_up_rounded, color: C.primary),
                      ),
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(
                          tooltip: tr('Show to someone'),
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _show(i),
                          icon: const Icon(Icons.fullscreen_rounded, color: C.muted, size: 20),
                        ),
                        IconButton(
                          tooltip: tr(_saved.contains(Phrasebook.phrases[i]['en']) ? 'Remove from saved' : 'Save'),
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _toggleSave(Phrasebook.phrases[i]['en'] as String),
                          icon: Icon(_saved.contains(Phrasebook.phrases[i]['en']) ? Icons.star_rounded : Icons.star_border_rounded,
                              color: _saved.contains(Phrasebook.phrases[i]['en']) ? const Color(0xFFE9B872) : C.muted, size: 20),
                        ),
                      ]),
                    ]),
                  ]),
                ),
              const SizedBox(height: 6),
              Text(
                  tr('Tap the speaker to hear it, or the full-screen button to show it to someone. Sound uses your phone or browser voice, so a few languages may not play on every device.'),
                  style: const TextStyle(color: C.muted, fontSize: 11.5)),
            ]),
    );
  }
}
