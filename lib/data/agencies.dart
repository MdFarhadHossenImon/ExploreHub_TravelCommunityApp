import 'package:supabase_flutter/supabase_flutter.dart';
import 'backend.dart';

/// A travel agency. Shown to travelers only after an admin checks its licence and approves it.
class Agency {
  final String id, ownerId, name, about, base, areas, phone, email, website, licenseNo, status;
  final String? logoUrl, reviewNote;
  final bool womenLed, womenOnlyTours, femaleGuides;
  final bool sample; // demo-mode example, never shown with real data
  const Agency({
    required this.id,
    required this.ownerId,
    required this.name,
    this.about = '',
    this.base = '',
    this.areas = '',
    this.phone = '',
    this.email = '',
    this.website = '',
    this.licenseNo = '',
    this.status = 'approved',
    this.logoUrl,
    this.reviewNote,
    this.womenLed = false,
    this.womenOnlyTours = false,
    this.femaleGuides = false,
    this.sample = false,
  });

  bool get verified => status == 'approved';

  /// Women-led, women-only trips or female guides.
  bool get womenFriendly => womenLed || womenOnlyTours || femaleGuides;

  factory Agency.fromRow(Map<String, dynamic> r) => Agency(
        id: r['id'] as String,
        ownerId: r['owner_id'] as String,
        name: r['name'] as String? ?? '',
        about: r['about'] as String? ?? '',
        base: r['base'] as String? ?? '',
        areas: r['areas'] as String? ?? '',
        phone: r['phone'] as String? ?? '',
        email: r['email'] as String? ?? '',
        website: r['website'] as String? ?? '',
        licenseNo: r['license_no'] as String? ?? '',
        status: r['status'] as String? ?? 'pending',
        logoUrl: r['logo_url'] as String?,
        reviewNote: r['review_note'] as String?,
        womenLed: r['women_led'] == true,
        womenOnlyTours: r['women_only_tours'] == true,
        femaleGuides: r['female_guides'] == true,
      );

  Map<String, dynamic> toRow() => {
        'name': name,
        'about': about,
        'base': base,
        'areas': areas,
        'phone': phone,
        'email': email,
        'website': website,
        'license_no': licenseNo,
        'women_led': womenLed,
        'women_only_tours': womenOnlyTours,
        'female_guides': femaleGuides,
      };
}

/// A trip package an agency sells. [price] is per person in USD (shown in the app currency).
class Tour {
  final String id, agencyId, title, destination, meetingPoint, cancellation;
  final String? placeId;
  final int days, maxPeople;
  final double price;
  final List<DateTime> startDates;
  final bool womenOnly, active;
  final List<String> itinerary, includes, excludes;
  Agency? agency;
  Tour({
    required this.id,
    required this.agencyId,
    required this.title,
    this.placeId,
    this.destination = '',
    this.days = 1,
    this.price = 0,
    this.startDates = const [],
    this.maxPeople = 12,
    this.womenOnly = false,
    this.meetingPoint = '',
    this.itinerary = const [],
    this.includes = const [],
    this.excludes = const [],
    this.cancellation = '',
    this.active = true,
    this.agency,
  });

  /// Departure dates from today on.
  List<DateTime> get upcomingDates {
    final today = DateTime.now();
    final d0 = DateTime(today.year, today.month, today.day);
    return startDates.where((d) => !d.isBefore(d0)).toList()..sort();
  }

  static List<String> _list(dynamic v) => v is List ? [for (final x in v) '$x'] : const [];

  factory Tour.fromRow(Map<String, dynamic> r) => Tour(
        id: r['id'] as String,
        agencyId: r['agency_id'] as String,
        title: r['title'] as String? ?? '',
        placeId: r['place_id'] as String?,
        destination: r['destination'] as String? ?? '',
        days: (r['days'] as num?)?.toInt() ?? 1,
        price: (r['price'] as num?)?.toDouble() ?? 0,
        startDates: [for (final d in _list(r['start_dates'])) DateTime.parse(d)],
        maxPeople: (r['max_people'] as num?)?.toInt() ?? 12,
        womenOnly: r['women_only'] == true,
        meetingPoint: r['meeting_point'] as String? ?? '',
        itinerary: _list(r['itinerary']),
        includes: _list(r['includes']),
        excludes: _list(r['excludes']),
        cancellation: r['cancellation'] as String? ?? '',
        active: r['active'] != false,
        agency: r['agencies'] is Map ? Agency.fromRow(Map<String, dynamic>.from(r['agencies'] as Map)) : null,
      );

  Map<String, dynamic> toRow() => {
        'agency_id': agencyId,
        'title': title,
        'place_id': placeId,
        'destination': destination,
        'days': days,
        'price': price,
        'start_dates': [for (final d in startDates) d.toIso8601String().substring(0, 10)],
        'max_people': maxPeople,
        'women_only': womenOnly,
        'meeting_point': meetingPoint,
        'itinerary': itinerary,
        'includes': includes,
        'excludes': excludes,
        'cancellation': cancellation,
        'active': active,
      };
}

/// A traveler's request to book a tour.
class TourRequest {
  final String id, tourTitle, userName, phone, note, status;
  final String? agencyNote;
  final DateTime startDate, createdAt;
  final int people;
  final double total;
  const TourRequest({
    required this.id,
    required this.tourTitle,
    required this.userName,
    required this.phone,
    required this.note,
    required this.status,
    required this.startDate,
    required this.createdAt,
    required this.people,
    required this.total,
    this.agencyNote,
  });

  factory TourRequest.fromRow(Map<String, dynamic> r) => TourRequest(
        id: r['id'] as String,
        tourTitle: (r['agency_tours'] is Map ? r['agency_tours']['title'] : null) as String? ?? '',
        userName: (r['profiles'] is Map ? r['profiles']['name'] : null) as String? ?? 'Traveler',
        phone: r['phone'] as String? ?? '',
        note: r['note'] as String? ?? '',
        status: r['status'] as String? ?? 'requested',
        agencyNote: r['agency_note'] as String?,
        startDate: DateTime.parse(r['start_date'] as String),
        createdAt: DateTime.parse(r['created_at'] as String),
        people: (r['people'] as num?)?.toInt() ?? 1,
        total: (r['total'] as num?)?.toDouble() ?? 0,
      );
}

/// Safety ratings for one place, averaged over travelers' reports.
class SafetySummary {
  final int ratings, womenRatings;
  final double overall;
  final double? women, night;
  final List<String> tags;
  const SafetySummary({required this.ratings, required this.overall, this.women, this.womenRatings = 0, this.night, this.tags = const []});

  factory SafetySummary.fromRow(Map<String, dynamic> r) => SafetySummary(
        ratings: (r['ratings'] as num?)?.toInt() ?? 0,
        overall: (r['overall'] as num?)?.toDouble() ?? 0,
        women: (r['women'] as num?)?.toDouble(),
        womenRatings: (r['women_ratings'] as num?)?.toInt() ?? 0,
        night: (r['night'] as num?)?.toDouble(),
        tags: r['top_tags'] is List ? [for (final t in r['top_tags'] as List) '$t'] : const [],
      );
}

/// Tags travelers can add when they rate how safe a place felt.
const safetyTags = [
  'Well lit at night',
  'Busy and public',
  'Police or guards nearby',
  'Friendly locals',
  'Women travel here alone',
  'Clean toilets',
  'Good mobile signal',
  'Isolated spots',
  'Pickpockets',
  'Harassment reported',
  'Unsafe after dark',
  'Scams or touts',
];

/// Supabase calls for agencies, tours, bookings and place safety.
class AgencyApi {
  static SupabaseClient get _c => Supabase.instance.client;

  static const _tourSelect = '*, agencies(*)';

  static Future<List<Agency>> agencies() async {
    final rows = await _c.from('agencies').select().eq('status', 'approved').order('created_at');
    return [for (final r in rows) Agency.fromRow(r)];
  }

  static Future<Agency?> mine() async {
    if (Backend.uid == null) return null;
    final r = await _c.from('agencies').select().eq('owner_id', Backend.uid!).maybeSingle();
    return r == null ? null : Agency.fromRow(r);
  }

  static Future<void> saveMine(Agency a, {bool resubmit = false}) async {
    final row = a.toRow();
    if (a.id.isEmpty) {
      await _c.from('agencies').insert({...row, 'owner_id': Backend.uid, 'status': 'pending'});
    } else {
      await _c.from('agencies').update({...row, if (resubmit) 'status': 'pending'}).eq('id', a.id);
    }
  }

  static Future<void> deleteMine(String id) => _c.from('agencies').delete().eq('id', id);

  static Future<List<Tour>> tours({String? placeId, String? agencyId, bool includeInactive = false}) async {
    var q = _c.from('agency_tours').select(_tourSelect);
    if (placeId != null) q = q.eq('place_id', placeId);
    if (agencyId != null) q = q.eq('agency_id', agencyId);
    if (!includeInactive) q = q.eq('active', true);
    final rows = await q.order('created_at', ascending: false);
    return [
      for (final r in rows)
        if (includeInactive || (r['agencies'] is Map && r['agencies']['status'] == 'approved')) Tour.fromRow(r),
    ];
  }

  static Future<void> saveTour(Tour t) async {
    if (t.id.isEmpty) {
      await _c.from('agency_tours').insert(t.toRow());
    } else {
      await _c.from('agency_tours').update(t.toRow()).eq('id', t.id);
    }
  }

  static Future<void> deleteTour(String id) => _c.from('agency_tours').delete().eq('id', id);

  static Future<void> requestTour(Tour t, DateTime start, int people, String phone, String note) => _c.rpc('request_tour', params: {
        'tour': t.id,
        'start_on': start.toIso8601String().substring(0, 10),
        'people': people,
        'phone': phone,
        'note': note,
      });

  /// Requests for the agency's own tours.
  static Future<List<TourRequest>> requestsForMyAgency(String agencyId) async {
    final rows = await _c
        .from('tour_bookings')
        .select('*, agency_tours!inner(title, agency_id), profiles(name)')
        .eq('agency_tours.agency_id', agencyId)
        .order('created_at', ascending: false);
    return [for (final r in rows) TourRequest.fromRow(r)];
  }

  static Future<void> answer(String requestId, bool confirm, String? note) =>
      _c.rpc('answer_tour_booking', params: {'req': requestId, 'confirm': confirm, 'note': (note ?? '').trim().isEmpty ? null : note!.trim()});

  // ---------- admin ----------
  static Future<List<Agency>> pending() async {
    final rows = await _c.from('agencies').select().eq('status', 'pending').order('created_at');
    return [for (final r in rows) Agency.fromRow(r)];
  }

  static Future<void> review(String id, bool approve, String? note) =>
      _c.rpc('review_agency', params: {'agency': id, 'approve': approve, 'note': (note ?? '').trim().isEmpty ? null : note!.trim()});

  // ---------- safety ----------
  static Future<SafetySummary?> safety(String placeId) async {
    final r = await _c.from('place_safety_summary').select().eq('place_id', placeId).maybeSingle();
    return r == null ? null : SafetySummary.fromRow(r);
  }

  static Future<Map<String, dynamic>?> mySafety(String placeId) async {
    if (Backend.uid == null) return null;
    return await _c.from('place_safety').select().eq('place_id', placeId).eq('user_id', Backend.uid!).maybeSingle();
  }

  static Future<void> rateSafety(String placeId, {required int overall, int? women, int? night, List<String> tags = const [], String note = ''}) =>
      _c.from('place_safety').upsert({
        'place_id': placeId,
        'user_id': Backend.uid,
        'overall': overall,
        'women': women,
        'night': night,
        'tags': tags,
        'note': note.trim(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });

  /// Places travelers rated safest for women (at least [minRatings] women-safety ratings).
  static Future<List<(String, SafetySummary)>> safestForWomen({int minRatings = 2, int limit = 8}) async {
    final rows = await _c.from('place_safety_summary').select().gte('women_ratings', minRatings).order('women', ascending: false).limit(limit);
    return [for (final r in rows) (r['place_id'] as String, SafetySummary.fromRow(r))];
  }
}

/// Examples for the offline demo only (no backend). Marked as samples in the UI.
final sampleAgencies = <Agency>[
  const Agency(
    id: 'sa1',
    ownerId: 'demo',
    name: 'Sample: Hill Trails Tours',
    about: 'Small-group trips to the hills of Bandarban and Sajek with local guides. Example listing shown in demo mode.',
    base: 'Chattogram, Bangladesh',
    areas: 'Bandarban, Sajek, Rangamati',
    phone: '+880 1000-000000',
    licenseNo: 'DEMO-001',
    womenLed: true,
    womenOnlyTours: true,
    femaleGuides: true,
    sample: true,
  ),
  const Agency(
    id: 'sa2',
    ownerId: 'demo',
    name: 'Sample: Coastline Holidays',
    about: "Beach and island trips: Cox's Bazar, Saint Martin and Kuakata. Example listing shown in demo mode.",
    base: 'Dhaka, Bangladesh',
    areas: "Cox's Bazar, Saint Martin, Kuakata",
    phone: '+880 1000-000001',
    licenseNo: 'DEMO-002',
    femaleGuides: true,
    sample: true,
  ),
];

/// [find] looks up an ExploreHub place id by name.
List<Tour> sampleTours(String? Function(String name) find) {
  final now = DateTime.now();
  DateTime d(int days) => DateTime(now.year, now.month, now.day).add(Duration(days: days));
  return [
    Tour(
      id: 'st1',
      agencyId: 'sa1',
      title: 'Women-only Sajek Valley weekend',
      placeId: find('Sajek'),
      destination: 'Sajek Valley',
      days: 3,
      price: 75,
      startDates: [d(12), d(26), d(40)],
      maxPeople: 14,
      womenOnly: true,
      meetingPoint: 'Arambagh bus counter, Dhaka, 10:30 PM',
      itinerary: ['Night bus to Khagrachari, jeep to Sajek, sunset at Konglak hill', 'Sunrise over the clouds, village walk, local lunch', 'Hazachora waterfall, return to Dhaka at night'],
      includes: ['AC bus both ways', 'Jeep', '2 nights in a cottage', 'All meals', 'Female tour leader', 'Entry fees'],
      excludes: ['Personal expenses', 'Travel insurance'],
      cancellation: 'Full refund up to 7 days before the trip, 50% up to 3 days before.',
      agency: sampleAgencies[0],
    ),
    Tour(
      id: 'st2',
      agencyId: 'sa2',
      title: "Cox's Bazar and Saint Martin family trip",
      placeId: find("Cox's Bazar"),
      destination: "Cox's Bazar",
      days: 4,
      price: 120,
      startDates: [d(9), d(23)],
      maxPeople: 20,
      meetingPoint: 'Cox\'s Bazar bus stand, 7:00 AM',
      itinerary: ['Arrive, beach walk, seafood dinner', 'Ship to Saint Martin, island cycling', 'Chera Dwip by boat, back to Cox\'s Bazar', 'Inani beach, Himchari, depart'],
      includes: ['Hotel (twin share)', 'Ship tickets', 'Breakfast and dinner', 'Guide'],
      excludes: ['Lunch', 'Bus to Cox\'s Bazar'],
      cancellation: 'Full refund up to 10 days before the trip.',
      agency: sampleAgencies[1],
    ),
  ];
}
