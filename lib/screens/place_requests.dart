import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/caret.dart';
import '../core/i18n.dart';
import '../core/levels.dart';
import '../core/theme.dart';
import '../data/backend.dart';
import '../data/mock_data.dart';
import '../data/place_requests.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';

/// Admin: places travelers tagged that are not on Explore yet.
class PlaceRequestsScreen extends StatefulWidget {
  const PlaceRequestsScreen({super.key});
  @override
  State<PlaceRequestsScreen> createState() => _PlaceRequestsScreenState();
}

class _PlaceRequestsScreenState extends State<PlaceRequestsScreen> {
  List<PlaceRequest>? _list;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final l = await PlaceRequestApi.pending();
      if (mounted) setState(() => _list = l);
    } catch (e) {
      if (!mounted) return;
      setState(() => _failed = true);
      toast(context, errText(e));
    }
  }

  @override
  Widget build(BuildContext context) => ScreenScaffold(
        title: tr('Place requests'),
        body: _list == null
            ? Center(child: _failed ? TextButton(onPressed: () { setState(() => _failed = false); _load(); }, child: Text(tr('Try again'))) : CircularProgressIndicator(color: C.primary))
            : _list!.isEmpty
                ? const EmptyState(Icons.inbox_rounded, 'No pending requests', 'New places that travelers tag in posts show up here.')
                : ListView(padding: const EdgeInsets.all(16), children: [
                    for (final r in _list!)
                      Card(
                        color: C.card,
                        child: ListTile(
                          leading: r.photos.isEmpty ? Icon(Icons.add_location_alt_outlined, color: C.primary) : AppImage(r.photos.first.$2, width: 48, height: 48, radius: 8),
                          title: Text(r.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text('${r.country}  ·  ${r.posts} ${tr(r.posts == 1 ? 'post' : 'posts')}'),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () async {
                            final done = await go<bool>(context, PlaceReviewScreen(r));
                            if (done == true) _load();
                          },
                        ),
                      ),
                  ]),
      );
}

class PlaceReviewScreen extends StatefulWidget {
  final PlaceRequest r;
  const PlaceReviewScreen(this.r, {super.key});
  @override
  State<PlaceReviewScreen> createState() => _PlaceReviewScreenState();
}

class _PlaceReviewScreenState extends State<PlaceReviewScreen> {
  late final _name = TextEditingController(text: widget.r.name);
  late final _country = TextEditingController(text: widget.r.country);
  late final _area = TextEditingController();
  final _about = TextEditingController();
  final _note = TextEditingController();
  String? _category;
  late String? _photo = widget.r.photos.firstOrNull?.$1;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_name, _country, _area, _about, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _decide(bool ok) async {
    if (ok && _category == null) return toast(context, tr('Choose a category'));
    final app = context.read<AppState>();
    setState(() => _busy = true);
    try {
      if (ok) {
        final country = _country.text.trim();
        await PlaceRequestApi.approve(widget.r.id,
            name: _name.text.trim(), country: country, location: _area.text.trim(), category: _category!, about: _about.text.trim(), continent: continentsOf([country]).firstOrNull, photoPost: _photo);
      } else {
        await PlaceRequestApi.decline(widget.r.id, _note.text.trim().isEmpty ? null : _note.text.trim());
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      return toast(context, errText(e));
    }
    app.pullRefresh(); // Explore and the request count
    if (!mounted) return;
    toast(context, ok ? tr('Added to Explore') : tr('Request declined'));
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.r;
    const gap = SizedBox(height: 12);
    return ScreenScaffold(
      title: r.name,
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (r.address.isNotEmpty) Text(r.address, style: TextStyle(color: C.muted, fontSize: 13)),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
              onPressed: () => launchUrl(r.mapsUri, mode: LaunchMode.externalApplication), icon: const Icon(Icons.map_outlined), label: Text(tr('Check on Google Maps'))),
        ),
        if (r.lat == null) Text(tr('Typed in by hand, so it has no map position.'), style: TextStyle(color: C.muted, fontSize: 12.5)),
        gap,
        TextField(controller: _name, decoration: InputDecoration(labelText: tr('Place name'))),
        gap,
        TextField(controller: _area, decoration: InputDecoration(labelText: tr('Area or district (optional)'))),
        gap,
        TextField(controller: _country, decoration: InputDecoration(labelText: tr('Country'))),
        gap,
        TextField(controller: _about, inputFormatters: multiline, maxLines: 3, maxLength: 2000, decoration: InputDecoration(labelText: tr('Short description (optional)'), counterText: '')),
        gap,
        Text(tr('Category'), style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final c in categories) ChoiceChip(label: Text(tr(c)), selected: _category == c, onSelected: (_) => setState(() => _category = c)),
        ]),
        if (r.photos.isNotEmpty) ...[
          gap,
          Text(tr('Photo for Explore (tap to choose or clear)'), style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final p in r.photos.take(8))
              GestureDetector(
                onTap: () => setState(() => _photo = _photo == p.$1 ? null : p.$1),
                child: Container(
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: _photo == p.$1 ? C.primary : Colors.transparent, width: 3)),
                  child: AppImage(p.$2, width: 96, height: 96, radius: 9),
                ),
              ),
          ]),
        ],
        gap,
        TextField(controller: _note, inputFormatters: multiline, maxLines: 2, decoration: InputDecoration(labelText: tr('Reason for declining (optional)'))),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: OutlinedButton(onPressed: _busy ? null : () => _decide(false), child: Text(tr('Decline')))),
          const SizedBox(width: 10),
          Expanded(child: FilledButton(onPressed: _busy ? null : () => _decide(true), child: Text(tr('Add to Explore')))),
        ]),
      ]),
    );
  }
}
