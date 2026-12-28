import 'package:flutter/material.dart';

import '../core/i18n.dart';
import '../core/levels.dart';
import '../core/theme.dart';
import '../data/mock_data.dart';
import '../data/models.dart';
import '../data/place_requests.dart';
import '../widgets/common.dart';

/// Search for the place of a post, like Facebook check-in: Explore places as you type,
/// then the whole map, then typing it in. Pops with a [TagPlace].
class PlacePickerScreen extends StatefulWidget {
  /// Map search, replaced in tests.
  final Future<List<TagPlace>> Function(String) search;
  const PlacePickerScreen({super.key, this.search = searchMap});
  @override
  State<PlacePickerScreen> createState() => _PlacePickerScreenState();
}

class _PlacePickerScreenState extends State<PlacePickerScreen> {
  final _q = TextEditingController();
  List<TagPlace>? _map; // results of the last map search
  bool _busy = false;
  bool _failed = false;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _searchMap() async {
    final q = _q.text.trim();
    if (q.length < 2 || _busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _failed = false;
      _map = null;
    });
    List<TagPlace>? found;
    try {
      found = await widget.search(q);
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (q != _q.text.trim()) return; // typed something else meanwhile
      _map = found;
      _failed = found == null;
    });
  }

  Future<void> _typeIn() async {
    final p = await showDialog<TagPlace>(context: context, builder: (_) => _TypePlaceDialog(_q.text.trim()));
    if (p != null && mounted) Navigator.pop(context, p);
  }

  @override
  Widget build(BuildContext context) {
    final q = _q.text.trim();
    final listed = matchPlaces(places, q);
    Widget head(String t) => Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 4), child: Text(tr(t), style: TextStyle(color: C.muted, fontSize: 12.5, fontWeight: FontWeight.w700)));
    Widget tile(TagPlace p) => ListTile(
          leading: Icon(p.isNew ? Icons.add_location_alt_outlined : Icons.location_on_rounded, color: C.primary),
          title: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(p.address, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: C.muted, fontSize: 12.5)),
          onTap: () => Navigator.pop(context, p),
        );
    return ScreenScaffold(
      title: tr('Tag a place'),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: TextField(
            controller: _q,
            autofocus: true,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _searchMap(),
            onChanged: (_) => setState(() {
              _map = null;
              _failed = false;
            }),
            decoration: InputDecoration(
              hintText: tr('Search a place, city or country'),
              prefixIcon: Icon(Icons.search_rounded, color: C.muted),
              suffixIcon: _q.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: tr('Clear'),
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => setState(() {
                        _q.clear();
                        _map = null;
                        _failed = false;
                      })),
            ),
          ),
        ),
        Expanded(
          child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
            if (q.length >= 2 && _map == null)
              ListTile(
                leading: _busy ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5)) : Icon(Icons.travel_explore_rounded, color: C.primary),
                title: Text('${tr('Search on the map')}: "$q"', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: C.primary, fontWeight: FontWeight.w700)),
                subtitle: Text(_failed ? tr("The map search didn't answer. Tap to try again.") : tr('Finds any place in the world'), style: TextStyle(color: C.muted, fontSize: 12.5)),
                onTap: _busy ? null : _searchMap,
              ),
            if (_map != null) ...[
              head('On the map'),
              for (final p in _map!) tile(p),
              if (_map!.isEmpty) Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 4), child: Text(tr('Nothing found on the map. Try another spelling.'), style: TextStyle(color: C.muted))),
              Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 0), child: Text('© OpenStreetMap contributors', style: TextStyle(color: C.muted, fontSize: 11))),
            ],
            if (q.isNotEmpty)
              ListTile(
                leading: Icon(Icons.edit_location_alt_outlined, color: C.primary),
                title: Text(tr('Another place (type it in)')),
                onTap: _typeIn,
              ),
            if (listed.isNotEmpty) head(q.isEmpty ? 'Popular on ExploreHub' : 'On ExploreHub'),
            for (final Place p in listed) tile(TagPlace.listed(p)),
          ]),
        ),
      ]),
    );
  }
}

class _TypePlaceDialog extends StatefulWidget {
  final String name;
  const _TypePlaceDialog(this.name);
  @override
  State<_TypePlaceDialog> createState() => _TypePlaceDialogState();
}

class _TypePlaceDialogState extends State<_TypePlaceDialog> {
  late final _name = TextEditingController(text: widget.name);
  String _country = '';

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final name = tidyPlace(_name.text);
    final ok = name.length >= 2 && _country.length >= 2;
    return AlertDialog(
      title: Text(tr('Add a place')),
      content: SizedBox(
        width: 360,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: _name, maxLength: 120, onChanged: (_) => setState(() {}), decoration: InputDecoration(labelText: tr('Place name'), hintText: tr('e.g. Bichanakandi, Sylhet'), counterText: '')),
          const SizedBox(height: 10),
          Autocomplete<String>(
            optionsBuilder: (v) => v.text.isEmpty ? const Iterable<String>.empty() : knownCountries.where((c) => c.toLowerCase().startsWith(v.text.toLowerCase())),
            onSelected: (c) => setState(() => _country = c),
            fieldViewBuilder: (context, ctl, focus, submit) => TextField(
              controller: ctl,
              focusNode: focus,
              maxLength: 60,
              onChanged: (v) => setState(() => _country = v.trim()),
              decoration: InputDecoration(labelText: tr('Country'), hintText: tr('Start typing, e.g. Bangladesh'), counterText: ''),
            ),
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancel'))),
        FilledButton(onPressed: ok ? () => Navigator.pop(context, TagPlace(name: name, country: _country)) : null, child: Text(tr('Add'))),
      ],
    );
  }
}
