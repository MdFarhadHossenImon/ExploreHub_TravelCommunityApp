import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:speech_to_text/speech_to_text.dart';
import '../core/i18n.dart';
import '../core/theme.dart';
import '../data/backend.dart';
import '../widgets/common.dart';
import 'phrasebook.dart';

/// A language the translator can listen to, translate and speak.
class TLang {
  final String code; // translation code (MyMemory / ISO 639-1)
  final String name, bn;
  final String voice; // BCP-47 locale for speech recognition and text-to-speech
  const TLang(this.code, this.name, this.bn, this.voice);
  String get label => isBangla ? bn : name;
}

/// English plus every phrasebook language.
List<TLang> translatorLangs() => [
      const TLang('en', 'English', 'ইংরেজি', 'en-US'),
      for (final l in Phrasebook.langs) TLang(l.code == 'zh' ? 'zh-CN' : l.code, l.name, l.bn, l.tts),
    ];

/// Translates text with free, keyless services: MyMemory straight from the device
/// (each traveler gets their own daily quota), then the `translate` Edge Function.
Future<String> translateText(String text, String from, String to) async {
  if (from == to) return text;
  try {
    final u = Uri.https('api.mymemory.translated.net', '/get', {'q': text, 'langpair': '$from|$to'});
    final r = await http.get(u).timeout(const Duration(seconds: 10));
    final d = jsonDecode(r.body) as Map<String, dynamic>;
    final out = (d['responseData'] as Map?)?['translatedText'] as String?;
    final status = d['responseStatus'];
    if (out != null && out.trim().isNotEmpty && (status == 200 || status == '200') && !out.contains('MYMEMORY WARNING')) {
      return out.trim();
    }
  } catch (_) {/* try the server next */}
  if (Backend.on) {
    final out = await Backend.translate(text, from, to);
    if (out != null && out.trim().isNotEmpty) return out.trim();
  }
  throw Exception(tr('Could not translate right now. Check your internet and try again.'));
}

class _Turn {
  final bool mine; // spoken by the traveler (top language) or the other person
  final String said, translated;
  final TLang toLang;
  _Turn(this.mine, this.said, this.translated, this.toLang);
}

/// Voice-to-voice translator: each person taps their own mic, speaks, and hears
/// the other language read out loud.
class TranslatorScreen extends StatefulWidget {
  final String? country;
  const TranslatorScreen({super.key, this.country});
  @override
  State<TranslatorScreen> createState() => _TranslatorScreenState();
}

class _TranslatorScreenState extends State<TranslatorScreen> {
  final _stt = SpeechToText();
  final _tts = FlutterTts();
  final _text = TextEditingController();
  final _scroll = ScrollController();
  List<TLang> _langs = [];
  late TLang _me, _them;
  bool _ready = false, _sttOk = false, _busy = false;
  bool? _listeningMine; // which side's mic is on
  String _partial = '';
  final _turns = <_Turn>[];

  @override
  void initState() {
    super.initState();
    Phrasebook.load().then((_) async {
      _langs = translatorLangs();
      TLang by(String c) => _langs.firstWhere((l) => l.code == c, orElse: () => _langs.first);
      _me = by(isBangla ? 'bn' : 'en');
      final local = widget.country == null ? null : Phrasebook.forCountry(widget.country!);
      _them = local != null && local.code != _me.code ? by(local.code == 'zh' ? 'zh-CN' : local.code) : by(isBangla ? 'en' : 'hi');
      if (mounted) setState(() => _ready = true);
      try {
        _sttOk = await _stt.initialize(onStatus: _onStatus, onError: (_) => _stopped());
      } catch (_) {
        _sttOk = false;
      }
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _stt.cancel();
    _tts.stop();
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onStatus(String s) {
    if ((s == 'done' || s == 'notListening') && _listeningMine != null && _partial.isEmpty) _stopped();
  }

  void _stopped() {
    if (mounted) setState(() => _listeningMine = null);
  }

  Future<void> _mic(bool mine) async {
    if (_listeningMine != null) {
      await _stt.stop();
      return;
    }
    if (!_sttOk) {
      toast(context, 'Voice input is not available here. Use Chrome or Safari, allow the microphone, or type below.');
      return;
    }
    await _tts.stop();
    final lang = mine ? _me : _them;
    setState(() {
      _listeningMine = mine;
      _partial = '';
    });
    try {
      await _stt.listen(
        listenOptions: SpeechListenOptions(
          localeId: lang.voice,
          listenFor: const Duration(seconds: 30),
          pauseFor: const Duration(seconds: 3),
          partialResults: true,
          cancelOnError: true,
        ),
        onResult: (r) {
          if (!mounted) return;
          setState(() => _partial = r.recognizedWords);
          if (r.finalResult) {
            final said = r.recognizedWords.trim();
            setState(() {
              _listeningMine = null;
              _partial = '';
            });
            if (said.isNotEmpty) _translate(said, mine);
          }
        },
      );
    } catch (_) {
      _stopped();
      if (mounted) toast(context, 'Could not use the microphone. Allow microphone access and try again.');
    }
  }

  Future<void> _translate(String said, bool mine) async {
    final from = mine ? _me : _them, to = mine ? _them : _me;
    setState(() => _busy = true);
    try {
      final out = await translateText(said, from.code, to.code);
      if (!mounted) return;
      setState(() => _turns.add(_Turn(mine, said, out, to)));
      _toEnd();
      await _speak(out, to);
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      });

  Future<void> _speak(String text, TLang lang) async {
    try {
      await _tts.stop();
      await _tts.setLanguage(lang.voice);
      await _tts.setSpeechRate(0.45);
      await _tts.speak(text);
    } catch (_) {/* no voice for this language on this device: the text is still shown */}
  }

  Future<TLang?> _pick(TLang current) => showModalBottomSheet<TLang>(
        context: context,
        isScrollControlled: true,
        builder: (c) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: .7,
          builder: (c, sc) => ListView(controller: sc, children: [
            ListTile(title: Text(tr('Choose language'), style: const TextStyle(fontWeight: FontWeight.w800))),
            for (final l in [..._langs]..sort((a, b) => a.name.compareTo(b.name)))
              ListTile(
                title: Text(l.label),
                trailing: l.code == current.code ? const Icon(Icons.check_rounded, color: C.primary) : null,
                onTap: () => Navigator.pop(c, l),
              ),
          ]),
        ),
      );

  Widget _langBtn(TLang l, ValueChanged<TLang> set) => Expanded(
        child: OutlinedButton(
          onPressed: _listeningMine != null ? null : () async {
            final v = await _pick(l);
            if (v != null) setState(() => set(v));
          },
          style: OutlinedButton.styleFrom(
            foregroundColor: C.ink,
            side: const BorderSide(color: C.line),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Flexible(child: Text(l.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700))),
            const Icon(Icons.arrow_drop_down_rounded),
          ]),
        ),
      );

  Widget _micBtn(bool mine) {
    final on = _listeningMine == mine;
    final lang = mine ? _me : _them;
    return Expanded(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          width: 72,
          height: 72,
          child: FilledButton(
            onPressed: _busy || (_listeningMine != null && !on) ? null : () => _mic(mine),
            style: FilledButton.styleFrom(
              shape: const CircleBorder(),
              padding: EdgeInsets.zero,
              backgroundColor: on ? C.danger : (mine ? C.primary : C.sky),
              foregroundColor: C.on,
            ),
            child: Icon(on ? Icons.stop_rounded : Icons.mic_rounded, size: 34),
          ),
        ),
        const SizedBox(height: 6),
        Text(on ? tr('Listening…') : trf('Speak {0}', [lang.label]),
            textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, color: C.muted)),
      ]),
    );
  }

  Widget _bubble(_Turn t) => Align(
        alignment: t.mine ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
            decoration: BoxDecoration(
              color: t.mine ? C.tint : C.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: C.line),
            ),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t.said, style: const TextStyle(color: C.muted, fontSize: 13)),
                  const SizedBox(height: 4),
                  SelectableText(t.translated, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                ]),
              ),
              Column(children: [
                IconButton(tooltip: tr('Listen'), onPressed: () => _speak(t.translated, t.toLang), icon: const Icon(Icons.volume_up_rounded, color: C.primary)),
                IconButton(
                  tooltip: tr('Copy'),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: t.translated));
                    toast(context, 'Copied');
                  },
                  icon: const Icon(Icons.copy_rounded, size: 18, color: C.muted),
                ),
              ]),
            ]),
          ),
        ),
      );

  void _send() {
    final v = _text.text.trim();
    if (v.isEmpty || _busy) return;
    _text.clear();
    _translate(v, true);
  }

  @override
  Widget build(BuildContext context) {
    return ScreenScaffold(
      title: tr('Voice translator'),
      maxWidth: 760,
      actions: [
        if (_turns.isNotEmpty) IconButton(tooltip: tr('Clear'), onPressed: () => setState(_turns.clear), icon: const Icon(Icons.delete_sweep_rounded)),
      ],
      body: !_ready
          ? const Center(child: CircularProgressIndicator())
          : Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Row(children: [
                  _langBtn(_me, (v) => _me = v),
                  IconButton(
                    tooltip: tr('Swap'),
                    onPressed: _listeningMine != null
                        ? null
                        : () => setState(() {
                              final t = _me;
                              _me = _them;
                              _them = t;
                            }),
                    icon: const Icon(Icons.swap_horiz_rounded, color: C.primary),
                  ),
                  _langBtn(_them, (v) => _them = v),
                ]),
              ),
              Expanded(
                child: _turns.isEmpty && _partial.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            const Icon(Icons.record_voice_over_rounded, size: 48, color: C.muted),
                            const SizedBox(height: 10),
                            Text(tr('Tap a mic and speak. The translation is shown and read out loud in the other language.'),
                                textAlign: TextAlign.center, style: const TextStyle(color: C.muted)),
                            if (!_sttOk) ...[
                              const SizedBox(height: 8),
                              Text(tr('Voice input needs Chrome, Edge or Safari and microphone access. You can also type below.'),
                                  textAlign: TextAlign.center, style: const TextStyle(color: C.muted, fontSize: 12)),
                            ],
                          ]),
                        ),
                      )
                    : ListView(controller: _scroll, padding: const EdgeInsets.fromLTRB(16, 8, 16, 8), children: [
                        for (final t in _turns) _bubble(t),
                        if (_partial.isNotEmpty)
                          Align(
                            alignment: _listeningMine == false ? Alignment.centerLeft : Alignment.centerRight,
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Text(_partial, style: const TextStyle(color: C.muted, fontStyle: FontStyle.italic)),
                            ),
                          ),
                      ]),
              ),
              if (_busy) const LinearProgressIndicator(minHeight: 2),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [_micBtn(true), _micBtn(false)]),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _text,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        hintText: trf('Or type in {0}', [_me.label]),
                        isDense: true,
                        suffixIcon: IconButton(onPressed: _send, icon: const Icon(Icons.send_rounded, color: C.primary)),
                      ),
                    ),
                  ]),
                ),
              ),
            ]),
    );
  }
}
