// Pumps the main screens at phone, tablet and desktop sizes and reports any
// "RenderFlex overflowed" layout errors. Run with --dart-define=PREVIEW=true.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:explorehub/core/theme.dart';
import 'package:explorehub/core/i18n.dart';
import 'package:explorehub/state/app_state.dart';
import 'package:explorehub/state/social_state.dart';
import 'package:explorehub/screens/shell.dart';
import 'package:explorehub/screens/auth.dart';
import 'package:explorehub/screens/phrasebook.dart';
import 'package:explorehub/screens/translator.dart';
import 'package:explorehub/screens/meetups.dart';
import 'package:explorehub/screens/groups.dart';
import 'package:explorehub/screens/messages.dart';
import 'package:explorehub/screens/friends.dart';
import 'package:explorehub/screens/festivals.dart';
import 'package:explorehub/screens/ai_planner.dart';
import 'package:explorehub/screens/waylo.dart';
import 'package:explorehub/screens/notifications.dart';
import 'package:explorehub/screens/safety.dart';
import 'package:explorehub/screens/feedback.dart';
import 'package:explorehub/screens/global_search.dart';
import 'package:explorehub/screens/trips.dart';
import 'package:explorehub/screens/profile.dart';
import 'package:explorehub/screens/edit_profile.dart';
import 'package:explorehub/screens/community.dart';
import 'package:explorehub/screens/stays.dart';
import 'package:explorehub/screens/bookings.dart';
import 'package:explorehub/screens/place_detail.dart';
import 'package:explorehub/screens/traveler_profile.dart';
import 'package:explorehub/screens/transport.dart';
import 'package:explorehub/screens/passport.dart';
import 'package:explorehub/screens/trip_tools.dart';
import 'package:explorehub/screens/live_sos.dart';
import 'package:explorehub/data/mock_data.dart';
import 'package:explorehub/data/social.dart';
import 'package:explorehub/data/agencies.dart';
import 'package:explorehub/data/models.dart';
import 'package:explorehub/data/place_requests.dart';
import 'package:explorehub/data/profile_extras.dart';
import 'package:explorehub/widgets/featured.dart';
import 'package:explorehub/screens/place_picker.dart';
import 'package:explorehub/screens/place_requests.dart';
import 'package:explorehub/screens/agencies.dart';

Future<void> _fonts() async {
  for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    final f = FontLoader('PlusJakartaSans_$w')..addFont(rootBundle.load('assets/google_fonts/PlusJakartaSans-$w.ttf'));
    await f.load();
  }
}

void main() {
  const sizes = {'phone-320': Size(320, 640), 'phone-375': Size(375, 740), 'phone-412': Size(412, 860), 'tablet-768': Size(768, 1024), 'laptop-1024': Size(1024, 700), 'desktop-1366': Size(1366, 800)};
  final screens = <String, Widget Function()>{
    'feed': () { shellTab.value = 0; return const Shell(); },
    'explore': () { shellTab.value = 1; return const Shell(); },
    'trips': () { shellTab.value = 3; return const Shell(); },
    'menu': () { shellTab.value = 4; return const Shell(); },
    'welcome': () => const WelcomeScreen(),
    'login': () => const LoginScreen(),
    'signup': () => const SignupScreen(),
    'phrasebook': () => const PhrasebookScreen(),
    'translator': () => const TranslatorScreen(),
    'meetups': () => const MeetupsScreen(),
    'create-meetup': () => const CreateMeetupScreen(),
    'groups': () => const GroupsScreen(),
    'messages': () => const MessagesScreen(),
    'friends': () => const FriendsScreen(),
    'festivals': () => const FestivalsScreen(),
    'smart-planner': () => const AiPlannerScreen(),
    'waylo': () => const WayloScreen(),
    'notifications': () => const NotificationsScreen(),
    'safety': () => const SafetyCenterScreen(),
    'guides': () => const GuidesScreen(),
    'feedback': () => const FeedbackScreen(),
    'search': () => const GlobalSearchScreen(),
    'create-trip': () => const CreateTripScreen(),
    'profile': () => const ProfileScreen(),
    'edit-profile': () => const EditProfileScreen(),
    'create-post': () => const CreatePostScreen(),
    'place-picker': () => const PlacePickerScreen(),
    'place-review': () => const PlaceReviewScreen(PlaceRequest({'id': 'x', 'name': 'Bichanakandi', 'country': 'Bangladesh', 'address': 'Bichanakandi, Gowainghat, Sylhet, Bangladesh', 'lat': 25.17, 'lng': 91.88}, [('a', 'gallery-1'), ('b', 'gallery-2')], 2)),
    'approved-place': () => PlaceDetailScreen(place: Place.fromRow(const {'id': 'user-1', 'name': 'Bichanakandi', 'location': 'Sylhet', 'country': 'Bangladesh', 'category': 'Nature', 'hub': 'Bichanakandi', 'rating': 0, 'reviews': 0, 'price': 0, 'about': '', 'season': '', 'last_mode': 'car', 'last_detail': '', 'last_duration': '', 'facilities': <String>[], 'lat': 25.17, 'lng': 91.88, 'popularity': 1})),
    'stays': () => const StaysScreen(),
    'bookings': () => const Scaffold(body: BookingsScreen()),
    'place': () => PlaceDetailScreen(place: places.first),
    'place-2': () => PlaceDetailScreen(place: places[3]),
    'traveler': () => TravelerProfileScreen(traveler: travelers.first),
    'my-profile': () => const TravelerProfileScreen(traveler: Traveler(id: meId, name: 'Emmie Watson', seed: 'me', handle: 'emmie', home: 'Dhaka', bio: '', countries: ['Bangladesh'])),
    'featured-editor': () => HighlightEditor(edit: demoExtras('Emmie Watson', 'me', seedPosts()).highlights.last),
    'featured-viewer': () => HighlightViewer(demoExtras('Emmie Watson', 'me', seedPosts()).highlights.first, isMe: true),
    'chat': () => ChatScreen(conversation: seedConversations().first),
    'group': () => GroupDetailScreen(group: seedGroups().first),
    'trip': () => TripDetailScreen(trip: seedTrips().first),
    'trip-expenses': () => TripExpensesScreen(trip: seedTrips().first),
    'trip-packing': () => TripPackingScreen(trip: seedTrips().first),
    'flight': () => const TransportScreen(type: 'flight'),
    'bus': () => const TransportScreen(type: 'bus'),
    'passport': () => const PassportScreen(name: 'Traveler'),
    'sos': () => const SosScreen(),
    'agencies': () => const AgenciesScreen(),
    'agencies-women': () => const AgenciesScreen(womenFirst: true),
    'agency': () => AgencyDetailScreen(agency: sampleAgencies.first),
    'tour': () => TourDetailScreen(tour: sampleTours((n) => places.first.id).first),
    'agency-apply': () => const AgencyApplyScreen(),
    'tour-edit': () => TourEditScreen(agency: sampleAgencies.first),
    'agency-review': () => const AgencyReviewScreen(),
    'followers': () => FollowListScreen(userId: 'x', name: 'x', followers: true),
  };
  final problems = <String>[];

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    GoogleFonts.config.allowRuntimeFetching = false;
    await _fonts();
    final nb = FontLoader('NotoSansBengali')..addFont(rootBundle.load('assets/fonts/NotoSansBengali.ttf'));
    await nb.load();
    appLang.value = const String.fromEnvironment('LANG', defaultValue: 'en');
    appTheme.value = const String.fromEnvironment('THEME', defaultValue: 'dark');
  });
  tearDownAll(() {
    // ignore: avoid_print
    print('OVERFLOWS (${problems.length}):\n${problems.join('\n')}');
  });

  for (final s in screens.entries) {
    for (final z in sizes.entries) {
      testWidgets('${s.key} @ ${z.key}', (t) async {
        t.view.physicalSize = z.value;
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final old = FlutterError.onError;
        FlutterError.onError = (d) {
          final m = d.exceptionAsString();
          if (m.contains('overflowed')) {
            final loc = RegExp(r'lib/[\w/]+\.dart:\d+').firstMatch(d.toString())?.group(0) ?? '?';
            problems.add('${s.key} @ ${z.key}: ${m.split('\n').first} at $loc');
          }
        };
        try {
          final app = context0();
          await t.pumpWidget(MultiProvider(
            providers: [ChangeNotifierProvider(create: (_) => app), ChangeNotifierProvider(create: (_) => SocialState())],
            child: MaterialApp(theme: buildTheme(), home: s.value()),
          ));
          for (var i = 0; i < 6; i++) {
            await t.pump(const Duration(milliseconds: 300));
          }
        } catch (e) {
          problems.add('${s.key} @ ${z.key}: CRASH ${e.toString().split('\n').first}');
        } finally {
          await t.pumpWidget(const SizedBox());
          await t.pump(const Duration(seconds: 10));
          FlutterError.onError = old;
        }
      });
    }
  }
}

AppState context0() {
  final a = AppState();
  try {
    a.login('traveler@explorehub.app');
  } catch (_) {}
  return a;
}
