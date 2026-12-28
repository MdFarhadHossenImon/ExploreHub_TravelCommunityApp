import 'package:flutter/material.dart';
import '../core/i18n.dart';
import 'live_sos.dart';
import 'passport.dart';
import 'phrasebook.dart';
import 'translator.dart';
import 'agencies.dart';
import 'festivals.dart';
import 'ai_planner.dart';
import 'waylo.dart';
import 'package:provider/provider.dart';

import '../core/responsive.dart';
import '../core/theme.dart';
import '../state/app_state.dart';
import '../state/social_state.dart';
import '../widgets/common.dart';
import '../widgets/lang_switch.dart';
import '../widgets/theme_switch.dart';
import '../widgets/pull_refresh.dart';
import '../widgets/social_widgets.dart';
import 'bookings.dart';
import 'feedback.dart';
import 'safety.dart';
import 'friends.dart';
import 'groups.dart';
import 'meetups.dart';
import 'messages.dart';
import 'notifications.dart';
import 'place_requests.dart';
import 'profile.dart';
import 'shell.dart';
import 'traveler_profile.dart';
import 'transport.dart';

/// Menu tab: profile card, shortcut grid and settings.
class MenuScreen extends StatelessWidget {
  const MenuScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final social = context.watch<SocialState>();
    final w = MediaQuery.sizeOf(context).width;
    final cols = w >= 900
        ? 4
        : w >= 600
            ? 3
            : 2;
    final items = <(IconData, String, String?, VoidCallback)>[
      if (s.placeRequests != null)
        (Icons.add_location_alt_rounded, 'Place requests', s.placeRequests == 0 ? null : '${s.placeRequests} new', () => go(context, const PlaceRequestsScreen())),
      (Icons.explore_rounded, 'Waylo', 'Ask me anything', () => go(context, const WayloScreen())),
      (Icons.people_alt_rounded, 'Travel buddies', social.incoming.isEmpty ? null : '${social.incoming.length} new', () => go(context, const FriendsScreen())),
      (Icons.chat_bubble_rounded, 'Messages', social.unreadChats == 0 ? null : '${social.unreadChats} unread', () => go(context, const MessagesScreen())),
      (Icons.groups_rounded, 'Groups', '${social.joined.length} joined', () => go(context, const GroupsScreen())),
      (
        Icons.event_rounded,
        'Meetups',
        social.meetups.where((m) => !m.isPast).isEmpty ? null : '${social.meetups.where((m) => !m.isPast).length} upcoming',
        () => go(context, const MeetupsScreen())
      ),
      (Icons.map_rounded, 'Trip planner', '${social.trips.length} plans', () => shellTab.value = 3),
      (Icons.auto_awesome_rounded, 'Smart trip planner', null, () => go(context, const AiPlannerScreen())),
      (Icons.confirmation_number_rounded, 'Bookings', null, () => go(context, const Scaffold(body: BookingsScreen()))),
      (Icons.smart_display_rounded, 'Watch', null, () => shellTab.value = 2),
      (Icons.bookmark_rounded, 'Saved', null, () => go(context, const SavedPlacesScreen())),
      (Icons.badge_rounded, 'Local guides', null, () => go(context, const GuidesScreen())),
      (Icons.luggage_rounded, 'Trips & agencies', null, () => go(context, const AgenciesScreen())),
      (Icons.share_location_rounded, 'Live location & SOS', null, () => go(context, const LiveMapScreen())),
      (Icons.menu_book_rounded, 'Travel passport', null, () => go(context, PassportScreen(name: s.name, saidCountries: s.countries))),
      (Icons.record_voice_over_rounded, 'Phrasebook', null, () => go(context, const PhrasebookScreen())),
      (Icons.g_translate_rounded, 'Voice translator', null, () => go(context, const TranslatorScreen())),
      (Icons.celebration_rounded, 'Festivals & events', null, () => go(context, const FestivalsScreen())),
      (Icons.notifications_rounded, 'Notifications', s.unread == 0 ? null : '${s.unread} new', () => go(context, const NotificationsScreen())),
    ];
    return Scaffold(
      appBar: Bp.isWide(context)
          ? null
          : AppBar(
              automaticallyImplyLeading: false,
              centerTitle: false,
              title: Text(tr('Menu'), style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              actions: [...headerActions(context), const SizedBox(width: 12)],
            ),
      body: Constrained(
        maxWidth: 900,
        child: PullRefresh(
            child: ListView(padding: const EdgeInsets.all(16), children: [
          Panel(
            onTap: () => go(context, TravelerProfileScreen(traveler: me(s))),
            child: Row(children: [
              Avatar(s.avatarSeed, name: s.name, radius: 26),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  Text(tr('See your traveler profile'), style: TextStyle(color: C.muted, fontSize: 12.5)),
                ]),
              ),
              Icon(Icons.chevron_right_rounded, color: C.iconSoft),
            ]),
          ),
          const SizedBox(height: 16),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: cols, mainAxisExtent: 92, crossAxisSpacing: 10, mainAxisSpacing: 10),
            itemCount: items.length,
            itemBuilder: (c, i) {
              final it = items[i];
              return Panel(
                padding: const EdgeInsets.all(12),
                onTap: it.$4,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(it.$1, color: C.icon, size: 26),
                  const Spacer(),
                  Text(tr(it.$2), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                  if (it.$3 != null) Text(tr(it.$3!), style: TextStyle(color: C.muted, fontSize: 11.5)),
                ]),
              );
            },
          ),
          const SizedBox(height: 16),
          InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => go(context, const FeedbackScreen()),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: LinearGradient(colors: [C.primary.withValues(alpha: .25), C.primary.withValues(alpha: .08)]),
                border: Border.all(color: C.primary.withValues(alpha: .5)),
              ),
              child: Row(children: [
                Icon(Icons.rate_review_rounded, color: C.icon, size: 30),
                SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr('Give feedback'), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                    SizedBox(height: 2),
                    Text(tr('Tell us what to improve. We read every answer.'), style: TextStyle(color: C.muted, fontSize: 12)),
                  ]),
                ),
                Icon(Icons.chevron_right_rounded, color: C.icon),
              ]),
            ),
          ),
          const SizedBox(height: 16),
          Panel(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(Icons.translate_rounded, color: C.icon, size: 20),
                const SizedBox(width: 8),
                Text(tr('Language'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              ]),
              const SizedBox(height: 10),
              const LangSwitch(),
            ]),
          ),
          const SizedBox(height: 16),
          Panel(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(Icons.contrast_rounded, color: C.icon, size: 20),
                const SizedBox(width: 8),
                Text(tr('Appearance'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              ]),
              const SizedBox(height: 10),
              const ThemeSwitch(),
            ]),
          ),
          const SizedBox(height: 16),
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Column(children: [
              ListTile(
                leading: Icon(Icons.settings_rounded, color: C.iconSoft),
                title: Text(tr('Settings & privacy'), style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
                trailing: Icon(Icons.chevron_right_rounded, color: C.iconSoft),
                onTap: () => go(context, const ProfileScreen(standalone: true)),
              ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(Icons.verified_user_rounded, color: C.iconSoft),
                title: Text(tr('Safety center'), style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
                subtitle: Text(tr('Travel advisories, emergency numbers, report a user'), style: TextStyle(color: C.muted, fontSize: 12)),
                trailing: Icon(Icons.chevron_right_rounded, color: C.iconSoft),
                onTap: () => go(context, const SafetyCenterScreen()),
              ),
            ]),
          ),
        ])),
      ),
    );
  }
}
