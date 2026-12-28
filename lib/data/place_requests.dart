import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'mock_data.dart';
import 'models.dart';

/// The place a post is tagged with: one from Explore ([placeId]) or a new one found on the map or typed in.
class TagPlace {
  final String? placeId;
  final String name, country, address;
  final double? lat, lng;
  const TagPlace({this.placeId, required this.name, required this.country, this.address = '', this.lat, this.lng});
  TagPlace.listed(Place p) : this(placeId: p.id, name: p.name, country: p.country, address: p.where, lat: p.lat, lng: p.lng);

  bool get isNew => placeId == null;
}

/// Explore places matching [query]: names that start with it first, then names, then areas and countries.
List<Place> matchPlaces(List<Place> all, String query, {int limit = 50}) {
  final words = query.toLowerCase().split(RegExp(r'[\s,]+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return all.take(limit).toList();
  final q = words.join(' ');
  final ranked = <(int, int, Place)>[];
  for (final (i, p) in all.indexed) {
    final name = p.name.toLowerCase();
    final text = '$name ${p.location} ${p.country}'.toLowerCase();
    if (!words.every(text.contains)) continue;
    ranked.add((name.startsWith(q) ? 0 : name.contains(q) ? 1 : 2, i, p));
  }
  ranked.sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2));
  return [for (final r in ranked.take(limit)) r.$3];
}

double _km(double la1, double lo1, double la2, double lo2) {
  const r = pi / 180;
  final a = pow(sin((la2 - la1) * r / 2), 2) + cos(la1 * r) * cos(la2 * r) * pow(sin((lo2 - lo1) * r / 2), 2);
  return 12742 * asin(sqrt(a));
}

/// Turns OpenStreetMap search results into places. One that Explore already lists becomes that listed place.
List<TagPlace> parseMapResults(List rows, List<Place> all) {
  final out = <TagPlace>[];
  final seen = <String>{};
  for (final e in rows) {
    final a = (e['address'] as Map?) ?? const {};
    final country = '${a['country'] ?? ''}'.trim();
    final full = '${e['display_name'] ?? ''}';
    final own = '${e['name'] ?? ''}'.trim();
    final name = own.isNotEmpty ? own : full.split(',').first.trim();
    final lat = double.tryParse('${e['lat']}'), lng = double.tryParse('${e['lon']}');
    if (name.length < 2 || name.length > 120 || country.length < 2 || country.length > 60 || lat == null || lng == null) continue;
    final listed = all.where((p) => p.name.toLowerCase() == name.toLowerCase() && p.lat != null && p.lng != null && _km(p.lat!, p.lng!, lat, lng) < 15).firstOrNull;
    if (!seen.add(listed?.id ?? '${name.toLowerCase()}|${lat.toStringAsFixed(2)}|${lng.toStringAsFixed(2)}')) continue;
    out.add(listed != null
        ? TagPlace.listed(listed)
        : TagPlace(name: name, country: country, address: full.length > 300 ? full.substring(0, 300) : full, lat: lat, lng: lng));
  }
  return out;
}

/// Searches the whole world on OpenStreetMap. Only call it when the person asks: the service does not allow search-as-you-type.
Future<List<TagPlace>> searchMap(String query) async {
  final u = Uri.https('nominatim.openstreetmap.org', '/search', {'q': query, 'format': 'jsonv2', 'limit': '15', 'addressdetails': '1', 'accept-language': 'en'});
  final r = await http.get(u).timeout(const Duration(seconds: 15));
  if (r.statusCode != 200) throw Exception('map search ${r.statusCode}');
  return parseMapResults(jsonDecode(utf8.decode(r.bodyBytes)) as List, places);
}

/// A place travelers tagged that is not on Explore yet, waiting for an admin.
class PlaceRequest {
  final Map<String, dynamic> row;

  /// Waiting posts (id, photo) with a public photo the admin may use for the place.
  final List<(String, String)> photos;
  final int posts;
  const PlaceRequest(this.row, this.photos, this.posts);

  String get id => row['id'] as String;
  String get name => row['name'] as String;
  String get country => row['country'] as String;
  String get address => row['address'] as String? ?? '';
  double? get lat => (row['lat'] as num?)?.toDouble();
  double? get lng => (row['lng'] as num?)?.toDouble();

  Uri get mapsUri => Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': lat != null && lng != null ? '$lat,$lng' : '$name, $country'});
}

class PlaceRequestApi {
  static SupabaseClient get _c => Supabase.instance.client;

  static Future<int> pendingCount() => _c.from('place_requests').count(CountOption.exact).eq('status', 'pending');

  static Future<List<PlaceRequest>> pending() async {
    final rows = await _c
        .from('place_requests')
        .select('*, posts!posts_place_request_id_fkey(id, media_url, is_video, audience)')
        .eq('status', 'pending')
        .order('created_at');
    return [
      for (final r in rows)
        PlaceRequest(
          r,
          [
            for (final p in r['posts'] as List)
              if (p['audience'] == 'public' && p['is_video'] != true && '${p['media_url']}'.isNotEmpty) (p['id'] as String, p['media_url'] as String),
          ],
          (r['posts'] as List).length,
        ),
    ];
  }

  static Future<void> approve(String id, {required String name, required String country, required String location, required String category, String about = '', String? continent, String? photoPost}) =>
      _c.rpc('review_place_request', params: {
        'req': id, 'approve': true, 'p_name': name, 'p_country': country, 'p_location': location, 'p_category': category, 'p_about': about, 'p_continent': continent, 'p_photo_post': photoPost,
      });

  static Future<void> decline(String id, String? note) => _c.rpc('review_place_request', params: {'req': id, 'approve': false, 'note': note});
}
