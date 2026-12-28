import 'package:flutter/material.dart';
import '../core/i18n.dart';
import 'package:provider/provider.dart';

import '../core/responsive.dart';
import '../core/theme.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/personal_fields.dart';
import '../widgets/lang_switch.dart';
import '../widgets/pull_refresh.dart';
import 'auth.dart';
import 'community.dart';
import 'search.dart';
import 'shell.dart';
import 'traveler_profile.dart';
import '../widgets/social_widgets.dart' show compact;
import '../state/social_state.dart';
import '../data/social.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/env.dart';
import '../data/backend.dart';
import '../data/mock_data.dart';
import '../widgets/theme_switch.dart';
import '../widgets/video_grid.dart';
import 'watch.dart';

/// Settings & privacy (opened from Menu and from "Edit profile").
class ProfileScreen extends StatelessWidget {
  final bool standalone;
  const ProfileScreen({super.key, this.standalone = false});

  Widget _tile(IconData icon, String title, VoidCallback? onTap, {String? trailing, Color? color}) => ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(icon, color: color ?? C.muted),
        title: Text(tr(title), style: TextStyle(fontSize: 14, color: color)),
        trailing: trailing == null ? null : Text(tr(trailing), style: TextStyle(color: C.muted, fontSize: 12.5)),
        onTap: onTap,
      );

  Widget _h(String t) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 4),
        child: Text(tr(t), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
      );

  Widget _stat(String v, String l, VoidCallback onTap) => Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(children: [
              Text(v, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
              Text(tr(l), style: TextStyle(color: C.muted, fontSize: 12)),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final mine = s.myPosts;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Settings & privacy')),
        automaticallyImplyLeading: false,
        leading: standalone ? const BackCircle() : null,
        leadingWidth: standalone ? 56 : null,
      ),
      body: Constrained(
        maxWidth: 640,
        child: PullRefresh(
            child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
          Center(child: Avatar(s.avatarSeed, name: s.name, radius: 46)),
          const SizedBox(height: 10),
          Center(child: Text(s.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600))),
          Center(child: Text(s.email, style: TextStyle(color: C.muted, fontSize: 13))),
          const SizedBox(height: 16),
          Row(children: [
            // Real numbers; each one opens the matching list.
            _stat('${mine.length}', 'Posts', () => go(context, TravelerProfileScreen(traveler: me(s)))),
            _stat(compact(s.followers), 'Followers', () => go(context, FollowListScreen(userId: Backend.uid ?? meId, name: s.name, followers: true))),
            _stat('${context.watch<SocialState>().trips.length}', 'Trips', () => openTab(context, 3)),
          ]),
          if (mine.isNotEmpty) ...[
            _h('My posts'),
            const SizedBox(height: 8),
            SizedBox(
              height: 142,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: mine.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (c, i) => mine[i].isVideo
                    // Videos keep their tall reel shape.
                    ? SizedBox(width: 80, child: VideoTile(mine[i], radius: 12, onTap: () => go(context, WatchScreen(reels: [mine[i]]))))
                    : GestureDetector(
                  onTap: () => go(context, Scaffold(appBar: AppBar(title: Text(tr('My post'))), body: SingleChildScrollView(child: PostCard(mine[i])))),
                  child: AppImage(mine[i].imageSeed, width: 107, height: 142, radius: 12),
                ),
              ),
            ),
          ],
          _h('My Account'),
          _tile(Icons.person_outline_rounded, tr('Personal information'), () => go(context, const PersonalInfoScreen())),
          _tile(Icons.language_rounded, tr('Language'), () {
            showModalBottomSheet(
              context: context,
              builder: (c) => SafeArea(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  for (final l in const [('en', 'English'), ('bn', 'বাংলা')])
                    ListTile(
                      title: Text(l.$2),
                      trailing: l.$1 == appLang.value ? Icon(Icons.check_rounded, color: C.primary) : null,
                      onTap: () {
                        Navigator.pop(c);
                        switchLang(context, l.$1);
                      },
                    ),
                ]),
              ),
            );
          }, trailing: isBangla ? 'বাংলা' : 'English'),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              Icon(Icons.contrast_rounded, color: C.muted),
              const SizedBox(width: 16),
              Expanded(child: Text(tr('Appearance'), style: const TextStyle(fontSize: 14))),
              const SizedBox(width: 210, child: ThemeSwitch()),
            ]),
          ),
          _tile(Icons.bookmark_border_rounded, tr('Saved places'), () => go(context, const SavedPlacesScreen())),
          _tile(
              Icons.shield_outlined,
              tr('Privacy Policy'),
              () => launchUrl(Uri.parse(Env.privacyUrl), mode: LaunchMode.externalApplication)),
          _tile(Icons.description_outlined, tr('Terms of Service'), () => launchUrl(Uri.parse(Env.termsUrl), mode: LaunchMode.externalApplication)),
          _h('Notifications'),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: Icon(Icons.notifications_none_rounded, color: C.muted),
            title: Text(tr('Push Notifications'), style: TextStyle(fontSize: 14)),
            value: s.push,
            activeColor: C.ok,
            onChanged: s.setPush,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: Icon(Icons.local_offer_outlined, color: C.muted),
            title: Text(tr('Promotional Notifications'), style: TextStyle(fontSize: 14)),
            value: s.promo,
            activeColor: C.ok,
            onChanged: s.setPromo,
          ),
          _h('More'),
          _tile(
              Icons.help_outline_rounded,
              tr('Help Center'),
              () => go(
                  context,
                  const _InfoScreen('Help Center', [
                    ('How do I plan a trip?', 'Open a place and tap Plan this trip, or use the Trip planner. For flights, trains, buses and hotels, Explore shows estimates and opens the booking site.'),
                    ('Does ExploreHub take payments?', 'No. ExploreHub does not sell tickets or take payments. You book and pay with the hotel, operator, agency or guide directly.'),
                    ('How do I share photos?', 'Go to Community and tap Share trip.'),
                  ]))),
          _tile(Icons.logout_rounded, tr('Log Out'), () async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (c) => AlertDialog(
                title: Text(tr('Log out of ExploreHub?')),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Stay'))),
                  FilledButton(style: FilledButton.styleFrom(backgroundColor: C.danger), onPressed: () => Navigator.pop(c, true), child: Text(tr('Log out'))),
                ],
              ),
            );
            if (ok == true && context.mounted) {
              await s.logout();
              shellTab.value = 0;
              if (context.mounted) goRoot(context, const WelcomeScreen());
            }
          }, color: C.danger),
          _tile(Icons.delete_forever_outlined, tr('Delete account'), () async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (c) => AlertDialog(
                title: Text(tr('Delete your account?')),
                content: Text(tr('This permanently deletes your profile, posts, comments, saved items and bookings. It cannot be undone.')),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Keep account'))),
                  FilledButton(style: FilledButton.styleFrom(backgroundColor: C.danger), onPressed: () => Navigator.pop(c, true), child: Text(tr('Delete forever'))),
                ],
              ),
            );
            if (ok == true && context.mounted) {
              try {
                await s.deleteAccount();
                shellTab.value = 0;
                if (context.mounted) goRoot(context, const WelcomeScreen());
              } catch (e) {
                if (context.mounted) toast(context, errText(e));
              }
            }
          }, color: C.danger),
        ])),
      ),
    );
  }
}

class SavedPlacesScreen extends StatelessWidget {
  const SavedPlacesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ids = context.watch<AppState>().savedPlaces;
    final list = places.where((p) => ids.contains(p.id)).toList();
    return ScreenScaffold(
      title: tr('Saved places'),
      body: list.isEmpty
          ? const EmptyState(Icons.bookmark_border_rounded, 'Nothing saved yet', 'Tap the bookmark on any place to keep it for later.')
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: list.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (c, i) => SizedBox(height: 116, child: PlaceCard(list[i])),
            ),
    );
  }
}

class _InfoScreen extends StatelessWidget {
  final String title;
  final List<(String, String)> sections;
  const _InfoScreen(this.title, this.sections);

  @override
  Widget build(BuildContext context) => ScreenScaffold(
        title: title,
        body: ListView(padding: const EdgeInsets.all(20), children: [
          for (final s in sections) ...[
            Text(tr(s.$1), style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Text(tr(s.$2), style: TextStyle(color: C.muted, height: 1.6)),
            const SizedBox(height: 18),
          ],
        ]),
      );
}
