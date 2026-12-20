import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/currency.dart';
import '../core/i18n.dart';
import '../core/theme.dart';
import '../data/agencies.dart';
import '../data/backend.dart';
import '../data/mock_data.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/social_widgets.dart';

const _green = Color(0xFF2EB67D);

String? _findPlace(String name) => places.where((p) => p.name.toLowerCase().contains(name.toLowerCase())).firstOrNull?.id;
const _pink = Color(0xFFE88DB0);

String _date(DateTime d) {
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day} ${m[d.month - 1]} ${d.year}';
}

/// Small coloured pill: "Verified agency", "Women-led", "Women only"...
class Pill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  const Pill(this.icon, this.label, this.color, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: color.withValues(alpha: .14), borderRadius: BorderRadius.circular(20), border: Border.all(color: color.withValues(alpha: .55))),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Flexible(child: Text(tr(label), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 11.5))),
        ]),
      );
}

List<Widget> agencyPills(Agency a) => [
      if (a.sample) const Pill(Icons.science_rounded, 'Sample', C.muted),
      if (a.verified && !a.sample) const Pill(Icons.verified_rounded, 'Verified agency', _green),
      if (a.womenLed) const Pill(Icons.female_rounded, 'Women-led', _pink),
      if (a.womenOnlyTours) const Pill(Icons.groups_rounded, 'Women-only trips', _pink),
      if (a.femaleGuides) const Pill(Icons.badge_rounded, 'Female guides', _pink),
    ];

/// Trip packages and the verified agencies that run them.
class AgenciesScreen extends StatefulWidget {
  final Place? place;
  final bool womenFirst;
  const AgenciesScreen({super.key, this.place, this.womenFirst = false});
  @override
  State<AgenciesScreen> createState() => _AgenciesScreenState();
}

class _AgenciesScreenState extends State<AgenciesScreen> {
  List<Agency> _agencies = [];
  List<Tour> _tours = [];
  Agency? _mine;
  bool _admin = false, _loading = true;
  int _pending = 0;
  int _view = 0; // 0 trips, 1 agencies
  late bool _women = widget.womenFirst;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!Backend.on) {
      _agencies = sampleAgencies;
      _tours = sampleTours(_findPlace);
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final r = await Future.wait([AgencyApi.agencies(), AgencyApi.tours(placeId: widget.place?.id)]);
      _agencies = r[0] as List<Agency>;
      _tours = r[1] as List<Tour>;
      if (Backend.uid != null) {
        _mine = await AgencyApi.mine();
        _admin = await Backend.isAdmin();
        if (_admin) _pending = (await AgencyApi.pending()).length;
      }
      _error = null;
    } catch (e) {
      _error = errText(e);
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final tours = _tours.where((t) => !_women || t.womenOnly || (t.agency?.womenFriendly ?? false)).toList();
    final agencies = _agencies.where((a) => !_women || a.womenFriendly).toList();
    return ScreenScaffold(
      title: widget.place == null ? tr('Trips & agencies') : trf('Trips to {0}', [widget.place!.name]),
      maxWidth: 760,
      body: RefreshIndicator(
        color: C.primary,
        onRefresh: _load,
        child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(16), children: [
          if (_admin)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: OutlinedButton.icon(
                onPressed: () async {
                  await go(context, const AgencyReviewScreen());
                  _load();
                },
                icon: const Icon(Icons.admin_panel_settings_rounded),
                label: Text(trf('Review agency requests ({0})', [_pending])),
              ),
            ),
          Text(tr('Book a whole trip with a verified agency: transport, stay, food and guide in one package.'), style: const TextStyle(color: C.muted, fontSize: 13, height: 1.4)),
          const SizedBox(height: 12),
          SegmentedButton<int>(
            segments: [
              ButtonSegment(value: 0, icon: const Icon(Icons.luggage_rounded, size: 18), label: Text(tr('Trips'))),
              ButtonSegment(value: 1, icon: const Icon(Icons.storefront_rounded, size: 18), label: Text(tr('Agencies'))),
            ],
            selected: {_view},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => _view = s.first),
          ),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            FilterChip(
              avatar: const Icon(Icons.female_rounded, size: 18, color: _pink),
              label: Text(tr('Women-friendly')),
              selected: _women,
              onSelected: (v) => setState(() => _women = v),
            ),
          ]),
          const SizedBox(height: 12),
          if (_loading)
            const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
          else if (_error != null)
            EmptyState(Icons.cloud_off_rounded, 'Could not load trips', _error!)
          else if (_view == 0) ...[
            if (tours.isEmpty)
              EmptyState(Icons.luggage_rounded, 'No trips yet', widget.place == null ? 'Verified agencies will list their trips here.' : 'No agency lists a trip here yet.')
            else
              for (final t in tours) TourCard(t),
          ] else ...[
            if (agencies.isEmpty)
              const EmptyState(Icons.storefront_rounded, 'No verified agencies yet', 'Agencies appear here after we check their trade licence.')
            else
              for (final a in agencies) _AgencyCard(a),
          ],
          const SizedBox(height: 18),
          _OwnerCard(mine: _mine, onChanged: _load),
        ]),
      ),
    );
  }
}

class _AgencyCard extends StatelessWidget {
  final Agency a;
  const _AgencyCard(this.a);
  @override
  Widget build(BuildContext context) => Panel(
        margin: const EdgeInsets.only(bottom: 12),
        onTap: () => go(context, AgencyDetailScreen(agency: a)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Avatar(a.logoUrl ?? 'agency-${a.id}', name: a.name, radius: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(a.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
              const SizedBox(height: 2),
              Text([if (a.base.isNotEmpty) a.base, if (a.areas.isNotEmpty) trf('Trips to {0}', [a.areas])].join(' · '),
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.muted, fontSize: 12.5)),
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: agencyPills(a)),
            ]),
          ),
          const Icon(Icons.chevron_right_rounded, color: C.muted),
        ]),
      );
}

class TourCard extends StatelessWidget {
  final Tour t;
  const TourCard(this.t, {super.key});
  @override
  Widget build(BuildContext context) {
    final next = t.upcomingDates;
    final place = t.placeId == null ? null : places.where((p) => p.id == t.placeId).firstOrNull;
    return Panel(
      margin: const EdgeInsets.only(bottom: 12),
      padding: EdgeInsets.zero,
      onTap: () => go(context, TourDetailScreen(tour: t)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (place != null) AppImage(place.photo, height: 120, width: double.infinity, radius: 0),
        Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 6, runSpacing: 6, children: [
              if (t.womenOnly) const Pill(Icons.female_rounded, 'Women only', _pink),
              Pill(Icons.schedule_rounded, trf('{0} days', [t.days]), C.primary),
              if (t.agency?.verified == true && t.agency?.sample != true) const Pill(Icons.verified_rounded, 'Verified agency', _green),
            ]),
            const SizedBox(height: 8),
            Text(t.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 2),
            Text([if (t.agency != null) t.agency!.name, if (t.destination.isNotEmpty) t.destination].join(' · '),
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.muted, fontSize: 12.5)),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: Text(next.isEmpty ? tr('Ask for dates') : trf('Next: {0}', [_date(next.first)]),
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5)),
              ),
              Text(money(t.price), style: const TextStyle(color: C.primary, fontWeight: FontWeight.w800, fontSize: 16)),
              Text(' ${tr('/ person')}', style: const TextStyle(color: C.muted, fontSize: 11.5)),
            ]),
          ]),
        ),
      ]),
    );
  }
}

/// "Run a travel agency?" for owners: apply, see status, or manage.
class _OwnerCard extends StatelessWidget {
  final Agency? mine;
  final VoidCallback onChanged;
  const _OwnerCard({required this.mine, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    final a = mine;
    final (title, sub, btn) = a == null
        ? ('Run a travel agency?', 'List your trips on ExploreHub. We check your trade licence first, then travelers can book you.', 'Apply to list my agency')
        : a.status == 'pending'
            ? ('Your agency is under review', 'We check your licence and contact details. You will get a notification.', 'Open my agency')
            : a.status == 'rejected'
                ? ('Agency not approved', a.reviewNote ?? 'Please check your details and send it again.', 'Fix and resend')
                : ('${a.name} is verified', 'Add trips and answer booking requests.', 'Manage my agency');
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: C.tint, borderRadius: BorderRadius.circular(16), border: Border.all(color: C.primary.withValues(alpha: .4))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.storefront_rounded, color: C.primary),
          const SizedBox(width: 10),
          Expanded(child: Text(tr(title), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
        ]),
        const SizedBox(height: 6),
        Text(tr(sub), style: const TextStyle(color: C.muted, fontSize: 12.5, height: 1.4)),
        const SizedBox(height: 10),
        PrimaryButton(btn, outlined: true, onPressed: () async {
          if (!Backend.on) return toast(context, 'Sign in with the live app to list an agency.');
          await go(context, a == null ? const AgencyApplyScreen() : MyAgencyScreen(agency: a));
          onChanged();
        }),
      ]),
    );
  }
}

class AgencyDetailScreen extends StatefulWidget {
  final Agency agency;
  const AgencyDetailScreen({super.key, required this.agency});
  @override
  State<AgencyDetailScreen> createState() => _AgencyDetailScreenState();
}

class _AgencyDetailScreenState extends State<AgencyDetailScreen> {
  List<Tour>? _tours;

  @override
  void initState() {
    super.initState();
    if (!Backend.on) {
      _tours = sampleTours(_findPlace).where((t) => t.agencyId == widget.agency.id).toList();
    } else {
      AgencyApi.tours(agencyId: widget.agency.id).then((t) {
        if (mounted) setState(() => _tours = t);
      }).catchError((_) {
        if (mounted) setState(() => _tours = []);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.agency;
    Widget contact(IconData i, String label, String url) => OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: C.ink, side: const BorderSide(color: C.line)),
          onPressed: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
          icon: Icon(i, size: 18, color: C.primary),
          label: Text(tr(label)),
        );
    final web = a.website.isEmpty ? null : (a.website.startsWith('http') ? a.website : 'https://${a.website}');
    return ScreenScaffold(
      title: a.name,
      maxWidth: 760,
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [
          Avatar(a.logoUrl ?? 'agency-${a.id}', name: a.name, radius: 32),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(a.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 19)),
              if (a.base.isNotEmpty) Text(a.base, style: const TextStyle(color: C.muted, fontSize: 13)),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 6, runSpacing: 6, children: agencyPills(a)),
        if (a.about.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(a.about, style: const TextStyle(height: 1.5)),
        ],
        const SizedBox(height: 14),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (a.areas.isNotEmpty) _row(Icons.map_rounded, 'Trips to', a.areas),
            if (a.licenseNo.isNotEmpty) _row(Icons.verified_user_rounded, 'Trade licence', a.licenseNo),
            _row(Icons.shield_rounded, 'Checked by ExploreHub', a.sample ? tr('Sample listing') : tr('Licence and contact details checked before listing')),
          ]),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          if (a.phone.isNotEmpty) contact(Icons.call_rounded, 'Call', 'tel:${a.phone.replaceAll(' ', '')}'),
          if (a.phone.isNotEmpty) contact(Icons.chat_rounded, 'WhatsApp', 'https://wa.me/${a.phone.replaceAll(RegExp(r'[^0-9]'), '')}'),
          if (a.email.isNotEmpty) contact(Icons.mail_rounded, 'Email', 'mailto:${a.email}'),
          if (web != null) contact(Icons.public_rounded, 'Website', web),
        ]),
        const SizedBox(height: 20),
        Text(tr('Trips'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        const SizedBox(height: 10),
        if (_tours == null)
          const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
        else if (_tours!.isEmpty)
          Text(tr('No trips listed yet. Call or message the agency to ask.'), style: const TextStyle(color: C.muted))
        else
          for (final t in _tours!) TourCard(t..agency ??= a),
      ]),
    );
  }

  Widget _row(IconData i, String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(i, size: 18, color: C.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr(label), style: const TextStyle(color: C.muted, fontSize: 11.5)),
              Text(value, style: const TextStyle(fontSize: 13.5)),
            ]),
          ),
        ]),
      );
}

/// Everything about one trip, and booking it.
class TourDetailScreen extends StatelessWidget {
  final Tour tour;
  const TourDetailScreen({super.key, required this.tour});

  @override
  Widget build(BuildContext context) {
    final t = tour;
    final a = t.agency;
    final place = t.placeId == null ? null : places.where((p) => p.id == t.placeId).firstOrNull;
    Widget section(String title, List<Widget> children) => Padding(
          padding: const EdgeInsets.only(top: 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr(title), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
            const SizedBox(height: 8),
            ...children,
          ]),
        );
    Widget bullet(IconData i, Color c, String s) => Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(i, size: 17, color: c),
            const SizedBox(width: 8),
            Expanded(child: Text(s, style: const TextStyle(height: 1.4))),
          ]),
        );
    final dates = t.upcomingDates;
    return ScreenScaffold(
      title: tr('Trip details'),
      maxWidth: 760,
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        child: Row(children: [
          Expanded(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(money(t.price), style: const TextStyle(color: C.primary, fontWeight: FontWeight.w800, fontSize: 19)),
              Text(tr('per person'), style: const TextStyle(color: C.muted, fontSize: 11.5)),
            ]),
          ),
          SizedBox(
            width: 170,
            child: PrimaryButton('Book this trip', icon: Icons.event_available_rounded, onPressed: () => _book(context)),
          ),
        ]),
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (place != null) ...[
          AspectRatio(aspectRatio: 16 / 7, child: AppImage(place.photo, radius: 18)),
          const SizedBox(height: 14),
        ],
        Wrap(spacing: 6, runSpacing: 6, children: [
          if (t.womenOnly) const Pill(Icons.female_rounded, 'Women only', _pink),
          Pill(Icons.schedule_rounded, trf('{0} days', [t.days]), C.primary),
          Pill(Icons.groups_rounded, trf('Up to {0} people', [t.maxPeople]), C.sky),
        ]),
        const SizedBox(height: 8),
        Text(t.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 21, height: 1.25)),
        if (t.destination.isNotEmpty) Text(t.destination, style: const TextStyle(color: C.muted)),
        if (a != null) ...[
          const SizedBox(height: 12),
          Panel(
            onTap: () => go(context, AgencyDetailScreen(agency: a)),
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Avatar(a.logoUrl ?? 'agency-${a.id}', name: a.name, radius: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(a.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Wrap(spacing: 6, runSpacing: 6, children: agencyPills(a)),
                ]),
              ),
              const Icon(Icons.chevron_right_rounded, color: C.muted),
            ]),
          ),
        ],
        section('Departure dates', [
          if (dates.isEmpty)
            Text(tr('No fixed dates. Pick a date and the agency will confirm.'), style: const TextStyle(color: C.muted))
          else
            Wrap(spacing: 8, runSpacing: 8, children: [for (final d in dates) Chip(label: Text(_date(d)))]),
        ]),
        if (t.meetingPoint.isNotEmpty) section('Meeting point', [bullet(Icons.place_rounded, C.primary, t.meetingPoint)]),
        if (t.itinerary.isNotEmpty)
          section('Day by day', [
            for (var i = 0; i < t.itinerary.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    width: 52,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    decoration: BoxDecoration(color: C.tint, borderRadius: BorderRadius.circular(8)),
                    alignment: Alignment.center,
                    child: Text(trf('Day {0}', [i + 1]), style: const TextStyle(color: C.primary, fontWeight: FontWeight.w700, fontSize: 12)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(t.itinerary[i], style: const TextStyle(height: 1.45))),
                ]),
              ),
          ]),
        if (t.includes.isNotEmpty) section('Included', [for (final s in t.includes) bullet(Icons.check_circle_rounded, _green, s)]),
        if (t.excludes.isNotEmpty) section('Not included', [for (final s in t.excludes) bullet(Icons.remove_circle_outline_rounded, C.danger, s)]),
        if (t.cancellation.isNotEmpty) section('Cancellation', [Text(t.cancellation, style: const TextStyle(height: 1.45))]),
        section('How booking works', [
          bullet(Icons.looks_one_rounded, C.primary, tr('Send a request with your date and number of people. No payment in the app.')),
          bullet(Icons.looks_two_rounded, C.primary, tr('The agency calls you to confirm and tells you how to pay.')),
          bullet(Icons.looks_3_rounded, C.primary, tr('You get a notification, and the trip shows in My bookings.')),
        ]),
        const SizedBox(height: 20),
      ]),
    );
  }

  Future<void> _book(BuildContext context) async {
    if (!Backend.on || tour.agency?.sample == true) return toast(context, 'This is a sample trip. Real trips can be booked in the live app.');
    await showModalBottomSheet(context: context, isScrollControlled: true, builder: (c) => _BookSheet(tour));
  }
}

class _BookSheet extends StatefulWidget {
  final Tour t;
  const _BookSheet(this.t);
  @override
  State<_BookSheet> createState() => _BookSheetState();
}

class _BookSheetState extends State<_BookSheet> {
  DateTime? _date0;
  int _people = 1;
  final _phone = TextEditingController();
  final _note = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final d = widget.t.upcomingDates;
    if (d.isNotEmpty) _date0 = d.first;
    Backend.privateDetails().then((r) {
      final p = r?['phone'] as String?;
      if (mounted && p != null && _phone.text.isEmpty) setState(() => _phone.text = p);
    }).catchError((_) {});
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(context: context, firstDate: now, lastDate: now.add(const Duration(days: 365)), initialDate: _date0 ?? now.add(const Duration(days: 7)));
    if (d != null) setState(() => _date0 = d);
  }

  Future<void> _send() async {
    if (_date0 == null) return toast(context, 'Choose a date');
    if (_phone.text.trim().length < 6) return toast(context, 'Add a phone number so the agency can reach you');
    setState(() => _busy = true);
    try {
      await AgencyApi.requestTour(widget.t, _date0!, _people, _phone.text.trim(), _note.text.trim());
      if (!mounted) return;
      context.read<AppState>().pullRefresh();
      Navigator.pop(context);
      toast(context, 'Request sent. The agency will call you to confirm.');
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final dates = t.upcomingDates;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr('Book this trip'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
          Text(t.title, style: const TextStyle(color: C.muted)),
          const SizedBox(height: 14),
          Text(tr('Date'), style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          if (dates.isNotEmpty)
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final d in dates) ChoiceChip(label: Text(_date(d)), selected: _date0 == d, onSelected: (_) => setState(() => _date0 = d)),
            ])
          else
            OutlinedButton.icon(onPressed: _pickDate, icon: const Icon(Icons.event_rounded), label: Text(_date0 == null ? tr('Choose a date') : _date(_date0!))),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: Text(tr('People'), style: const TextStyle(fontWeight: FontWeight.w600))),
            IconButton(onPressed: _people > 1 ? () => setState(() => _people--) : null, icon: const Icon(Icons.remove_circle_outline_rounded)),
            Text('$_people', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            IconButton(onPressed: _people < t.maxPeople ? () => setState(() => _people++) : null, icon: const Icon(Icons.add_circle_outline_rounded)),
          ]),
          TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: tr('Phone / WhatsApp *'))),
          const SizedBox(height: 10),
          TextField(controller: _note, maxLines: 2, decoration: InputDecoration(labelText: tr('Note for the agency'), hintText: tr('e.g. 2 women traveling together, need a ground-floor room'))),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: Text(tr('Total'), style: const TextStyle(color: C.muted))),
            Text(money(t.price * _people), style: const TextStyle(color: C.primary, fontWeight: FontWeight.w800, fontSize: 18)),
          ]),
          Text(tr('You pay the agency after they confirm. ExploreHub never asks for card details.'), style: const TextStyle(color: C.muted, fontSize: 11.5)),
          const SizedBox(height: 12),
          PrimaryButton(_busy ? 'Sending...' : 'Send booking request', icon: Icons.send_rounded, onPressed: _busy ? null : _send),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- agency owners

class AgencyApplyScreen extends StatefulWidget {
  final Agency? existing;
  const AgencyApplyScreen({super.key, this.existing});
  @override
  State<AgencyApplyScreen> createState() => _AgencyApplyScreenState();
}

class _AgencyApplyScreenState extends State<AgencyApplyScreen> {
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _about = TextEditingController(text: widget.existing?.about ?? '');
  late final _base = TextEditingController(text: widget.existing?.base ?? '');
  late final _areas = TextEditingController(text: widget.existing?.areas ?? '');
  late final _phone = TextEditingController(text: widget.existing?.phone ?? '');
  late final _email = TextEditingController(text: widget.existing?.email ?? '');
  late final _web = TextEditingController(text: widget.existing?.website ?? '');
  late final _license = TextEditingController(text: widget.existing?.licenseNo ?? '');
  late bool _womenLed = widget.existing?.womenLed ?? false;
  late bool _womenOnly = widget.existing?.womenOnlyTours ?? false;
  late bool _femaleGuides = widget.existing?.femaleGuides ?? false;
  bool _agree = false, _busy = false;

  Future<void> _save() async {
    if (_name.text.trim().length < 2 || _phone.text.trim().length < 6 || _license.text.trim().isEmpty || _base.text.trim().isEmpty) {
      return toast(context, 'Please fill in all fields marked *');
    }
    if (widget.existing == null && !_agree) return toast(context, 'Please confirm the details are true');
    setState(() => _busy = true);
    try {
      await AgencyApi.saveMine(
        Agency(
          id: widget.existing?.id ?? '',
          ownerId: Backend.uid ?? '',
          name: _name.text.trim(),
          about: _about.text.trim(),
          base: _base.text.trim(),
          areas: _areas.text.trim(),
          phone: _phone.text.trim(),
          email: _email.text.trim(),
          website: _web.text.trim(),
          licenseNo: _license.text.trim(),
          womenLed: _womenLed,
          womenOnlyTours: _womenOnly,
          femaleGuides: _femaleGuides,
        ),
        resubmit: widget.existing?.status == 'rejected',
      );
      if (!mounted) return;
      toast(context, widget.existing == null ? 'Sent. We will check your agency and notify you.' : 'Saved');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _f(TextEditingController c, String label, {String? hint, TextInputType? kb, int lines = 1}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(controller: c, keyboardType: kb, maxLines: lines, decoration: InputDecoration(labelText: tr(label), hintText: hint == null ? null : tr(hint))),
      );

  @override
  Widget build(BuildContext context) => ScreenScaffold(
        title: widget.existing == null ? tr('List my agency') : tr('Edit agency'),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Text(tr('Travelers only see verified agencies. We check your trade licence and phone number before your agency goes live.'),
              style: const TextStyle(color: C.muted, fontSize: 12.5, height: 1.4)),
          const SizedBox(height: 14),
          _f(_name, 'Agency name *'),
          _f(_license, 'Trade licence or tourism registration no. *'),
          _f(_base, 'Office location *', hint: 'e.g. Dhaka, Bangladesh'),
          _f(_areas, 'Where you run trips', hint: "e.g. Sajek, Bandarban, Cox's Bazar"),
          _f(_phone, 'Phone / WhatsApp *', kb: TextInputType.phone),
          _f(_email, 'Email', kb: TextInputType.emailAddress),
          _f(_web, 'Website or Facebook page', kb: TextInputType.url),
          _f(_about, 'About your agency', hint: 'Your trips, group size, safety practices', lines: 4),
          const SizedBox(height: 4),
          Text(tr('For women travelers'), style: const TextStyle(fontWeight: FontWeight.w800)),
          SwitchListTile(contentPadding: EdgeInsets.zero, value: _womenLed, onChanged: (v) => setState(() => _womenLed = v), title: Text(tr('Women-led agency')), subtitle: Text(tr('Owned or run by women'))),
          SwitchListTile(contentPadding: EdgeInsets.zero, value: _womenOnly, onChanged: (v) => setState(() => _womenOnly = v), title: Text(tr('Runs women-only trips'))),
          SwitchListTile(contentPadding: EdgeInsets.zero, value: _femaleGuides, onChanged: (v) => setState(() => _femaleGuides = v), title: Text(tr('Has female guides'))),
          if (widget.existing == null)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _agree,
              onChanged: (v) => setState(() => _agree = v ?? false),
              title: Text(tr('These details are true, and ExploreHub may call to check them.'), style: const TextStyle(fontSize: 13)),
            ),
          const SizedBox(height: 8),
          PrimaryButton(_busy ? 'Saving...' : (widget.existing == null ? 'Send for verification' : 'Save'), icon: Icons.check_rounded, onPressed: _busy ? null : _save),
        ]),
      );
}

/// Agency owner's home: status, trips and booking requests.
class MyAgencyScreen extends StatefulWidget {
  final Agency agency;
  const MyAgencyScreen({super.key, required this.agency});
  @override
  State<MyAgencyScreen> createState() => _MyAgencyScreenState();
}

class _MyAgencyScreenState extends State<MyAgencyScreen> {
  late Agency _a = widget.agency;
  List<Tour> _tours = [];
  List<TourRequest> _requests = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      _a = await AgencyApi.mine() ?? _a;
      _tours = await AgencyApi.tours(agencyId: _a.id, includeInactive: true);
      _requests = _a.verified ? await AgencyApi.requestsForMyAgency(_a.id) : [];
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _answer(TourRequest r, bool confirm) async {
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(confirm ? tr('Confirm this booking?') : tr('Decline this booking?')),
        content: TextField(controller: note, maxLines: 2, decoration: InputDecoration(hintText: confirm ? tr('e.g. Pay 50% advance by bKash to 01...') : tr('Reason (optional)'))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(confirm ? tr('Confirm') : tr('Decline'))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await AgencyApi.answer(r.id, confirm, note.text);
      _load();
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = _a;
    final (Color col, String status) = switch (a.status) {
      'approved' => (_green, 'Verified: travelers can see and book you'),
      'rejected' => (C.danger, 'Not approved: ${a.reviewNote ?? 'please check your details and send again'}'),
      _ => (C.primary, 'Under review: we are checking your licence and phone'),
    };
    return ScreenScaffold(
      title: a.name,
      maxWidth: 760,
      actions: [
        IconButton(
          tooltip: tr('Edit agency'),
          icon: const Icon(Icons.edit_rounded),
          onPressed: () async {
            if (await go<bool>(context, AgencyApplyScreen(existing: a)) == true) _load();
          },
        ),
      ],
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.all(16), children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: col.withValues(alpha: .12), borderRadius: BorderRadius.circular(12), border: Border.all(color: col.withValues(alpha: .5))),
                  child: Text(tr(status), style: TextStyle(color: col, fontWeight: FontWeight.w600)),
                ),
                const SizedBox(height: 18),
                if (a.verified) ...[
                  Row(children: [
                    Expanded(child: Text(trf('Booking requests ({0})', [_requests.where((r) => r.status == 'requested').length]), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
                  ]),
                  const SizedBox(height: 8),
                  if (_requests.isEmpty) Text(tr('No requests yet.'), style: const TextStyle(color: C.muted)),
                  for (final r in _requests)
                    Panel(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(r.tourTitle, style: const TextStyle(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        Text('${r.userName} · ${trf('{0} people', [r.people])} · ${_date(r.startDate)}', style: const TextStyle(fontSize: 13)),
                        Text('${r.phone} · ${money(r.total)}', style: const TextStyle(color: C.muted, fontSize: 12.5)),
                        if (r.note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('"${r.note}"', style: const TextStyle(fontStyle: FontStyle.italic, fontSize: 12.5))),
                        const SizedBox(height: 8),
                        if (r.status == 'requested')
                          Wrap(spacing: 8, runSpacing: 8, children: [
                            FilledButton(onPressed: () => _answer(r, true), child: Text(tr('Confirm'))),
                            OutlinedButton(onPressed: () => _answer(r, false), child: Text(tr('Decline'))),
                            TextButton.icon(onPressed: () => launchUrl(Uri.parse('tel:${r.phone}')), icon: const Icon(Icons.call_rounded, size: 18), label: Text(tr('Call'))),
                          ])
                        else
                          Text(tr(r.status[0].toUpperCase() + r.status.substring(1)), style: TextStyle(color: r.status == 'confirmed' ? _green : C.muted, fontWeight: FontWeight.w700)),
                      ]),
                    ),
                  const SizedBox(height: 18),
                  Row(children: [
                    Expanded(child: Text(tr('Your trips'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
                    FilledButton.icon(
                      onPressed: () async {
                        if (await go<bool>(context, TourEditScreen(agency: a)) == true) _load();
                      },
                      icon: const Icon(Icons.add_rounded),
                      label: Text(tr('Add trip')),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  if (_tours.isEmpty) Text(tr('Add your first trip so travelers can book it.'), style: const TextStyle(color: C.muted)),
                  for (final t in _tours)
                    Panel(
                      margin: const EdgeInsets.only(bottom: 10),
                      onTap: () async {
                        if (await go<bool>(context, TourEditScreen(agency: a, tour: t)) == true) _load();
                      },
                      child: Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(t.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                            Text('${trf('{0} days', [t.days])} · ${money(t.price)}${t.active ? '' : ' · ${tr('Hidden')}'}', style: const TextStyle(color: C.muted, fontSize: 12.5)),
                          ]),
                        ),
                        const Icon(Icons.edit_rounded, color: C.muted, size: 18),
                      ]),
                    ),
                ],
              ]),
            ),
    );
  }
}

class TourEditScreen extends StatefulWidget {
  final Agency agency;
  final Tour? tour;
  const TourEditScreen({super.key, required this.agency, this.tour});
  @override
  State<TourEditScreen> createState() => _TourEditScreenState();
}

class _TourEditScreenState extends State<TourEditScreen> {
  late final Tour? t0 = widget.tour;
  late final _title = TextEditingController(text: t0?.title ?? '');
  late final _dest = TextEditingController(text: t0?.destination ?? '');
  late final _days = TextEditingController(text: '${t0?.days ?? 3}');
  late final _price = TextEditingController(text: t0 == null ? '' : fromUsd(t0!.price).toStringAsFixed(0));
  late final _max = TextEditingController(text: '${t0?.maxPeople ?? 12}');
  late final _meet = TextEditingController(text: t0?.meetingPoint ?? '');
  late final _itin = TextEditingController(text: t0?.itinerary.join('\n') ?? '');
  late final _inc = TextEditingController(text: t0?.includes.join('\n') ?? '');
  late final _exc = TextEditingController(text: t0?.excludes.join('\n') ?? '');
  late final _cancel = TextEditingController(text: t0?.cancellation ?? '');
  late String? _placeId = t0?.placeId;
  late bool _women = t0?.womenOnly ?? false;
  late bool _active = t0?.active ?? true;
  late final List<DateTime> _dates = [...?t0?.startDates];
  bool _busy = false;

  List<String> _lines(TextEditingController c) => c.text.split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

  Future<void> _save() async {
    final days = int.tryParse(_days.text.trim()) ?? 0;
    final price = double.tryParse(_price.text.trim().replaceAll(',', '')) ?? -1;
    if (_title.text.trim().length < 3 || days < 1 || price < 0) return toast(context, 'Please fill in all fields marked *');
    setState(() => _busy = true);
    try {
      await AgencyApi.saveTour(Tour(
        id: t0?.id ?? '',
        agencyId: widget.agency.id,
        title: _title.text.trim(),
        placeId: _placeId,
        destination: _dest.text.trim().isEmpty && _placeId != null ? placeById(_placeId!).name : _dest.text.trim(),
        days: days,
        price: toUsd(price),
        startDates: _dates..sort(),
        maxPeople: int.tryParse(_max.text.trim()) ?? 12,
        womenOnly: _women,
        meetingPoint: _meet.text.trim(),
        itinerary: _lines(_itin),
        includes: _lines(_inc),
        excludes: _lines(_exc),
        cancellation: _cancel.text.trim(),
        active: _active,
      ));
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Delete this trip?')),
        content: Text(tr('Booking requests for it are removed too. To stop new bookings but keep the history, switch off "Show to travelers" instead.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: C.danger), onPressed: () => Navigator.pop(c, true), child: Text(tr('Delete'))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await AgencyApi.deleteTour(t0!.id);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  Widget _f(TextEditingController c, String label, {String? hint, TextInputType? kb, int lines = 1}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(controller: c, keyboardType: kb, maxLines: lines, minLines: 1, decoration: InputDecoration(labelText: tr(label), hintText: hint == null ? null : tr(hint))),
      );

  @override
  Widget build(BuildContext context) => ScreenScaffold(
        title: t0 == null ? tr('Add trip') : tr('Edit trip'),
        actions: [if (t0 != null) IconButton(tooltip: tr('Delete'), onPressed: _delete, icon: const Icon(Icons.delete_outline_rounded))],
        body: ListView(padding: const EdgeInsets.all(16), children: [
          _f(_title, 'Trip name *', hint: 'e.g. 3-day Sajek Valley tour'),
          DropdownButtonFormField<String?>(
            value: _placeId,
            isExpanded: true,
            decoration: InputDecoration(labelText: tr('ExploreHub place (optional)')),
            items: [
              DropdownMenuItem(value: null, child: Text(tr('None'))),
              for (final p in places) DropdownMenuItem(value: p.id, child: Text('${p.name}, ${p.country}', overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) => setState(() => _placeId = v),
          ),
          const SizedBox(height: 12),
          _f(_dest, 'Destination', hint: 'e.g. Sajek Valley, Rangamati'),
          Row(children: [
            Expanded(child: _f(_days, 'Days *', kb: TextInputType.number)),
            const SizedBox(width: 10),
            Expanded(child: _f(_price, 'Price per person ($currencyCode) *', kb: TextInputType.number)),
          ]),
          _f(_max, 'Max group size', kb: TextInputType.number),
          Text(tr('Departure dates'), style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final d in _dates) InputChip(label: Text(_date(d)), onDeleted: () => setState(() => _dates.remove(d))),
            ActionChip(
              avatar: const Icon(Icons.add_rounded, size: 18),
              label: Text(tr('Add date')),
              onPressed: () async {
                final now = DateTime.now();
                final d = await showDatePicker(context: context, firstDate: now, lastDate: now.add(const Duration(days: 730)), initialDate: now.add(const Duration(days: 14)));
                if (d != null && !_dates.contains(d)) setState(() => _dates.add(d));
              },
            ),
          ]),
          const SizedBox(height: 12),
          _f(_meet, 'Meeting point and time', hint: 'e.g. Arambagh bus counter, 10:30 PM'),
          _f(_itin, 'Day by day plan (one line per day)', lines: 5),
          _f(_inc, 'Included (one per line)', hint: 'Transport\nHotel\nMeals', lines: 4),
          _f(_exc, 'Not included (one per line)', lines: 3),
          _f(_cancel, 'Cancellation and refund policy', lines: 2),
          SwitchListTile(contentPadding: EdgeInsets.zero, value: _women, onChanged: (v) => setState(() => _women = v), title: Text(tr('Women-only trip'))),
          SwitchListTile(contentPadding: EdgeInsets.zero, value: _active, onChanged: (v) => setState(() => _active = v), title: Text(tr('Show to travelers'))),
          const SizedBox(height: 8),
          PrimaryButton(_busy ? 'Saving...' : 'Save trip', icon: Icons.check_rounded, onPressed: _busy ? null : _save),
        ]),
      );
}

// ---------------------------------------------------------------- admin

class AgencyReviewScreen extends StatefulWidget {
  const AgencyReviewScreen({super.key});
  @override
  State<AgencyReviewScreen> createState() => _AgencyReviewScreenState();
}

class _AgencyReviewScreenState extends State<AgencyReviewScreen> {
  List<Agency>? _list;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final l = await AgencyApi.pending();
      if (mounted) setState(() => _list = l);
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  Future<void> _review(Agency a, bool approve) async {
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(approve ? trf('Approve {0}?', [a.name]) : trf('Reject {0}?', [a.name])),
        content: TextField(controller: note, maxLines: 2, decoration: InputDecoration(hintText: approve ? tr('Note (optional)') : tr('Reason, sent to the agency'))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(approve ? tr('Approve') : tr('Reject'))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await AgencyApi.review(a.id, approve, note.text);
      _load();
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  @override
  Widget build(BuildContext context) => ScreenScaffold(
        title: tr('Agency requests'),
        body: _list == null
            ? const Center(child: CircularProgressIndicator())
            : _list!.isEmpty
                ? const EmptyState(Icons.inbox_rounded, 'Nothing to review', 'New agency requests appear here.')
                : ListView(padding: const EdgeInsets.all(16), children: [
                    Text(tr('Before approving: call the phone number and check the trade licence or tourism board registration.'),
                        style: const TextStyle(color: C.muted, fontSize: 12.5)),
                    const SizedBox(height: 12),
                    for (final a in _list!)
                      Panel(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(a.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                          Text('${tr('Licence')}: ${a.licenseNo}', style: const TextStyle(fontSize: 13)),
                          Text('${a.base} · ${a.phone}${a.email.isEmpty ? '' : ' · ${a.email}'}', style: const TextStyle(color: C.muted, fontSize: 12.5)),
                          if (a.website.isNotEmpty) Text(a.website, style: const TextStyle(color: C.primary, fontSize: 12.5)),
                          if (a.about.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(a.about, style: const TextStyle(fontSize: 13))),
                          const SizedBox(height: 6),
                          Wrap(spacing: 6, runSpacing: 6, children: agencyPills(a)),
                          const SizedBox(height: 10),
                          Wrap(spacing: 8, runSpacing: 8, children: [
                            FilledButton(onPressed: () => _review(a, true), child: Text(tr('Approve'))),
                            OutlinedButton(onPressed: () => _review(a, false), child: Text(tr('Reject'))),
                            TextButton.icon(onPressed: () => launchUrl(Uri.parse('tel:${a.phone}')), icon: const Icon(Icons.call_rounded, size: 18), label: Text(tr('Call'))),
                          ]),
                        ]),
                      ),
                  ]),
      );
}
