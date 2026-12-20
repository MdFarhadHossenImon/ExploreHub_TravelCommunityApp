import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/env.dart';
import '../core/i18n.dart';
import '../core/theme.dart';
import '../data/backend.dart';
import '../data/social.dart';
import '../state/social_state.dart';
import '../widgets/common.dart';
import '../widgets/social_widgets.dart';

/// Who can see your live location.
class LiveAudience {
  final bool buddies;
  final List<String> people; // ExploreHub users picked one by one
  final bool link; // also make a private link for people without the app
  const LiveAudience({this.buddies = true, this.people = const [], this.link = false});
  bool get isEmpty => !buddies && people.isEmpty && !link;
}

/// The result of the share sheet: how long, and with whom.
class LiveShareChoice {
  final Duration? duration;
  final LiveAudience audience;
  const LiveShareChoice(this.duration, this.audience);
}

String liveLinkUrl(String token) => '${Env.webUrl}?live=$token';

/// Bottom sheet: choose how long and who sees your live location (buddies, anyone on
/// ExploreHub, or a private link for family and friends without the app).
/// With [askDuration] false it only edits the audience of a share that is already on.
Future<LiveShareChoice?> pickLiveShare(BuildContext context, {LiveAudience initial = const LiveAudience(), bool askDuration = true}) =>
    showModalBottomSheet<LiveShareChoice>(
      context: context,
      isScrollControlled: true,
      builder: (c) => _ShareSheet(initial: initial, askDuration: askDuration),
    );

class _ShareSheet extends StatefulWidget {
  final LiveAudience initial;
  final bool askDuration;
  const _ShareSheet({required this.initial, required this.askDuration});
  @override
  State<_ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<_ShareSheet> {
  late bool _buddies = widget.initial.buddies;
  late final Set<String> _people = {...widget.initial.people};
  late bool _link = widget.initial.link;
  Duration _d = const Duration(hours: 1);

  Future<void> _add() async {
    final picked = await showModalBottomSheet<Set<String>>(
      context: context,
      isScrollControlled: true,
      builder: (c) => _PeoplePicker(selected: _people),
    );
    if (picked == null) return;
    setState(() {
      _people
        ..clear()
        ..addAll(picked);
    });
  }

  @override
  Widget build(BuildContext context) {
    final buddyCount = context.watch<SocialState>().buddies.length;
    final chosen = [for (final id in _people) travelers.where((t) => t.id == id).firstOrNull].whereType<Traveler>().toList();
    final empty = !_buddies && _people.isEmpty && !_link;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(tr(widget.askDuration ? 'Share live location' : 'Who can see your location'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
            if (widget.askDuration) ...[
              const SizedBox(height: 12),
              Text(tr('For how long'), style: const TextStyle(color: C.muted, fontWeight: FontWeight.w700, fontSize: 12.5)),
              const SizedBox(height: 6),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final o in [(const Duration(hours: 1), '1 hour'), (const Duration(hours: 8), '8 hours'), (const Duration(hours: 24), '24 hours')])
                  ChoiceChip(label: Text(tr(o.$2)), selected: _d == o.$1, onSelected: (_) => setState(() => _d = o.$1)),
              ]),
            ],
            const SizedBox(height: 14),
            Text(tr('With whom'), style: const TextStyle(color: C.muted, fontWeight: FontWeight.w700, fontSize: 12.5)),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _buddies,
              onChanged: (v) => setState(() => _buddies = v ?? false),
              secondary: const Icon(Icons.handshake_rounded, color: C.primary),
              title: Text(tr('All my travel buddies'), style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(trf('{0} buddies', [buddyCount]), style: const TextStyle(color: C.muted, fontSize: 12)),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.person_add_alt_1_rounded, color: C.primary),
              title: Text(tr('Choose people on ExploreHub'), style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(tr('Anyone, not only buddies. They get a notification.'), style: const TextStyle(color: C.muted, fontSize: 12)),
              trailing: TextButton(onPressed: _add, child: Text(tr(_people.isEmpty ? 'Add' : 'Edit'))),
              onTap: _add,
            ),
            if (chosen.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(left: 40, bottom: 6),
                child: Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final t in chosen)
                    InputChip(
                      avatar: Avatar(t.seed, name: t.name, radius: 12),
                      label: Text(t.name.split(' ').first),
                      onDeleted: () => setState(() => _people.remove(t.id)),
                    ),
                ]),
              ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _link,
              onChanged: (v) => setState(() => _link = v ?? false),
              secondary: const Icon(Icons.link_rounded, color: C.primary),
              title: Text(tr('Family and friends without the app'), style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(tr('Get a private link to send by WhatsApp, SMS or anywhere. It stops working when sharing ends.'),
                  style: const TextStyle(color: C.muted, fontSize: 12)),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              onPressed: empty
                  ? null
                  : () => Navigator.pop(context, LiveShareChoice(widget.askDuration ? _d : null, LiveAudience(buddies: _buddies, people: _people.toList(), link: _link))),
              icon: const Icon(Icons.share_location_rounded),
              label: Text(tr(widget.askDuration ? 'Start sharing' : 'Save')),
            ),
            if (empty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(tr('Pick at least one: buddies, people, or a link.'), style: const TextStyle(color: C.muted, fontSize: 12)),
              ),
          ]),
        ),
      ),
    );
  }
}

/// Search and tick anyone on ExploreHub; buddies are listed first.
class _PeoplePicker extends StatefulWidget {
  final Set<String> selected;
  const _PeoplePicker({required this.selected});
  @override
  State<_PeoplePicker> createState() => _PeoplePickerState();
}

class _PeoplePickerState extends State<_PeoplePicker> {
  late final Set<String> _sel = {...widget.selected};
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final social = context.watch<SocialState>();
    final q = _q.toLowerCase().trim();
    final people = travelers
        .where((t) => t.id != Backend.uid && (q.isEmpty || t.name.toLowerCase().contains(q) || t.handle.toLowerCase().contains(q) || t.home.toLowerCase().contains(q)))
        .toList()
      ..sort((a, b) {
        final ab = social.buddies.contains(a.id) ? 0 : 1, bb = social.buddies.contains(b.id) ? 0 : 1;
        return ab != bb ? ab - bb : a.name.compareTo(b.name);
      });
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: .8,
      builder: (c, sc) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 4),
          child: Row(children: [
            Expanded(child: Text(tr('Choose people'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17))),
            FilledButton(onPressed: () => Navigator.pop(context, _sel), child: Text(trf('Done ({0})', [_sel.length]))),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
          child: TextField(
            onChanged: (v) => setState(() => _q = v),
            decoration: InputDecoration(prefixIcon: const Icon(Icons.search_rounded), hintText: tr('Search by name')),
          ),
        ),
        Expanded(
          child: people.isEmpty
              ? Center(child: Text(tr('No one found'), style: const TextStyle(color: C.muted)))
              : ListView.builder(
                  controller: sc,
                  itemCount: people.length,
                  itemBuilder: (c, i) {
                    final t = people[i];
                    return CheckboxListTile(
                      value: _sel.contains(t.id),
                      onChanged: (v) => setState(() => v == true ? _sel.add(t.id) : _sel.remove(t.id)),
                      secondary: PersonAvatar(t),
                      title: Text(t.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(social.buddies.contains(t.id) ? tr('Travel buddy') : (t.home.isEmpty ? '@${t.handle}' : t.home),
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.muted, fontSize: 12)),
                    );
                  },
                ),
        ),
      ]),
    );
  }
}

/// Shows the private link with buttons to copy it or send it.
Future<void> showLiveLink(BuildContext context, String url, {VoidCallback? onTurnOff}) => showModalBottomSheet<void>(
      context: context,
      builder: (c) {
        final text = '${tr('Follow my live location on ExploreHub:')} $url';
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('Your live location link'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
              const SizedBox(height: 4),
              Text(tr('Anyone with this link can see where you are until sharing ends. Send it only to people you trust.'),
                  style: const TextStyle(color: C.muted, fontSize: 12.5)),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: C.tint, borderRadius: BorderRadius.circular(12)),
                child: SelectableText(url, style: const TextStyle(fontSize: 12.5)),
              ),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                FilledButton.icon(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: url));
                    toast(c, tr('Link copied'));
                  },
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: Text(tr('Copy link')),
                ),
                OutlinedButton.icon(
                  onPressed: () => launchUrl(Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}'), mode: LaunchMode.externalApplication),
                  icon: const Icon(Icons.chat_rounded, size: 18),
                  label: const Text('WhatsApp'),
                ),
                OutlinedButton.icon(
                  onPressed: () => launchUrl(Uri.parse('sms:?body=${Uri.encodeComponent(text)}')),
                  icon: const Icon(Icons.sms_rounded, size: 18),
                  label: Text(tr('SMS')),
                ),
                if (onTurnOff != null)
                  TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: C.danger),
                    onPressed: () {
                      Navigator.pop(c);
                      onTurnOff();
                    },
                    icon: const Icon(Icons.link_off_rounded, size: 18),
                    label: Text(tr('Turn off link')),
                  ),
              ]),
            ]),
          ),
        );
      },
    );

/// What someone sees when they open a live-location link: works without an account.
class LiveLinkScreen extends StatefulWidget {
  final String token;
  const LiveLinkScreen({super.key, required this.token});
  @override
  State<LiveLinkScreen> createState() => _LiveLinkScreenState();
}

class _LiveLinkScreenState extends State<LiveLinkScreen> {
  final _map = MapController();
  Map<String, dynamic>? _d;
  bool _loading = true, _moved = false;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _load();
    _poll = Timer.periodic(const Duration(seconds: 30), (_) => _load());
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    Map<String, dynamic>? d;
    try {
      d = Backend.on ? await Backend.liveByToken(widget.token) : null;
    } catch (_) {
      d = _d; // keep the last position on a network hiccup
    }
    if (!mounted) return;
    setState(() {
      _d = d;
      _loading = false;
    });
    if (d != null && !_moved) {
      _moved = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        try {
          _map.move(LatLng((d!['lat'] as num).toDouble(), (d['lng'] as num).toDouble()), 15);
        } catch (_) {}
      });
    }
  }

  String _ago(DateTime t) {
    final m = DateTime.now().difference(t).inMinutes;
    if (m < 1) return tr('just now');
    if (m < 60) return trf('{0} min ago', [m]);
    return trf('{0} h ago', [m ~/ 60]);
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    final at = d == null ? null : LatLng((d['lat'] as num).toDouble(), (d['lng'] as num).toDouble());
    final name = '${d?['name'] ?? ''}';
    final avatar = d?['avatar_url'] as String?;
    return Scaffold(
      appBar: AppBar(title: Text(d == null ? tr('Live location') : trf("{0}'s live location", [name.split(' ').first]))),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : d == null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.location_off_rounded, size: 48, color: C.muted),
                      const SizedBox(height: 10),
                      Text(tr('This live location is no longer shared'), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                      const SizedBox(height: 6),
                      Text(tr('Sharing ended or the link was turned off. Ask them to send a new link.'), textAlign: TextAlign.center, style: const TextStyle(color: C.muted)),
                    ]),
                  ),
                )
              : Column(children: [
                  Expanded(
                    child: FlutterMap(
                      mapController: _map,
                      options: MapOptions(initialCenter: at!, initialZoom: 15, minZoom: 2, maxZoom: 18),
                      children: [
                        TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'com.explorehub.app'),
                        MarkerLayer(markers: [
                          Marker(
                            point: at,
                            width: 46,
                            height: 46,
                            child: Container(
                              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: C.primary, width: 3)),
                              child: Avatar(avatar ?? '', name: name, radius: 20),
                            ),
                          ),
                        ]),
                        const RichAttributionWidget(attributions: [TextSourceAttribution('OpenStreetMap contributors')]),
                      ],
                    ),
                  ),
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(children: [
                        Avatar(avatar ?? '', name: name, radius: 22),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                            Text(trf('Updated {0}', [_ago(DateTime.parse(d['updated_at'] as String).toLocal())]), style: const TextStyle(color: C.muted, fontSize: 12)),
                          ]),
                        ),
                        FilledButton.icon(
                          onPressed: () => launchUrl(Uri.parse('https://www.google.com/maps/dir/?api=1&destination=${at.latitude},${at.longitude}'), mode: LaunchMode.externalApplication),
                          icon: const Icon(Icons.directions_rounded, size: 18),
                          label: Text(tr('Directions')),
                        ),
                      ]),
                    ),
                  ),
                ]),
    );
  }
}
