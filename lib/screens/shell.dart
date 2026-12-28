import 'package:flutter/material.dart';
import 'waylo.dart';
import '../core/i18n.dart';
import 'package:provider/provider.dart';

import '../core/env.dart' show say;
import '../core/responsive.dart';
import '../core/theme.dart';
import '../data/backend.dart';
import '../data/models.dart';
import '../data/social.dart';
import '../state/app_state.dart';
import '../state/social_state.dart';
import '../widgets/common.dart';
import '../widgets/social_widgets.dart';
import 'community.dart';
import 'global_search.dart';
import 'home.dart';
import 'menu.dart';
import 'messages.dart';
import 'notifications.dart';
import 'passport.dart';
import 'traveler_profile.dart';
import 'trips.dart';
import 'watch.dart';

/// Lets any screen switch the main tab (0 Feed, 1 Explore, 2 Watch, 3 Trips, 4 Menu).
final ValueNotifier<int> shellTab = ValueNotifier<int>(0);

const _trips = 3, _menu = 4;

/// Pops back to the shell and selects [tab].
void openTab(BuildContext context, int tab) {
  Navigator.of(context).popUntil((r) => r.isFirst);
  shellTab.value = tab;
}

class _Dest {
  final IconData icon, active;
  final String label;
  const _Dest(this.icon, this.active, this.label);
}

const _dests = [
  _Dest(Icons.home_outlined, Icons.home_rounded, 'Home'),
  _Dest(Icons.explore_outlined, Icons.explore_rounded, 'Explore'),
  _Dest(Icons.smart_display_outlined, Icons.smart_display_rounded, 'Watch'),
  _Dest(Icons.map_outlined, Icons.map_rounded, 'Trips'),
  _Dest(Icons.menu_rounded, Icons.menu_rounded, 'Menu'),
];

/// Top-bar actions shared by the phone feed header and the desktop header.
List<Widget> headerActions(BuildContext context, {bool withSearch = true}) {
  final s = context.watch<AppState>();
  final social = context.watch<SocialState>();
  return [
    CircleAction(Icons.explore_rounded, () => go(context, const WayloScreen()), tooltip: 'Waylo'),
    const SizedBox(width: 8),
    if (withSearch) ...[
      CircleAction(Icons.search_rounded, () => go(context, const GlobalSearchScreen()), tooltip: tr('Search')),
      const SizedBox(width: 8),
    ],
    CircleAction(Icons.chat_bubble_rounded, () => go(context, const MessagesScreen()), badge: social.unreadChats, tooltip: tr('Messages')),
    const SizedBox(width: 8),
    CircleAction(Icons.notifications_rounded, () => go(context, const NotificationsScreen()), badge: s.unread, tooltip: tr('Notifications')),
  ];
}

/// Traveler id from a shared passport link (…/?passport=ID). Opened once, after signing in.
String? _passportId = () {
  final id = Uri.base.queryParameters['passport'];
  return id != null && RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(id) ? id : null;
}();

/// Post id from a shared post or reel link (…/?post=ID). Opened once, after signing in.
String? _postId = () {
  final id = Uri.base.queryParameters['post'];
  return id != null && RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(id) ? id : null;
}();

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  @override
  void initState() {
    super.initState();
    if (_passportId != null) WidgetsBinding.instance.addPostFrameCallback((_) => _openPassport());
    if (_postId != null) WidgetsBinding.instance.addPostFrameCallback((_) => _openPost());
  }

  void _openPassport() {
    final id = _passportId;
    if (id == null || !mounted) return;
    _passportId = null;
    final s = context.read<AppState>();
    go(context, id == Backend.uid ? PassportScreen(name: s.name, saidCountries: s.countries) : PassportScreen(userId: id));
  }

  Future<void> _openPost() async {
    final id = _postId;
    if (id == null || !Backend.on) return;
    _postId = null;
    Post? p;
    try {
      p = await Backend.postById(id);
    } catch (_) {
      return say(tr('Could not open this post. Check your internet and try the link again.'));
    }
    if (!mounted) return;
    if (p == null) return say(tr('This post is no longer available'));
    final post = p;
    go(
      context,
      post.isVideo
          ? WatchScreen(reels: [post])
          : Scaffold(appBar: AppBar(title: Text(tr('Post'))), body: SingleChildScrollView(child: PostCard(post))),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: shellTab,
      builder: (context, i, _) {
        const tabs = [CommunityScreen(), HomeScreen(), WatchScreen(), TripsHubScreen(), MenuScreen()];
        // Hidden tabs stay alive (instant switching) but their animations are paused.
        final body = IndexedStack(index: i, children: [
          for (var n = 0; n < tabs.length; n++) TickerMode(enabled: n == i, child: tabs[n]),
        ]);
        if (Bp.isWide(context)) {
          return Scaffold(body: Row(children: [_SideRail(index: i), Expanded(child: body)]));
        }
        // On phones Trips is opened from Menu, so the system Back button returns there.
        return PopScope(
          canPop: i != _trips,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) shellTab.value = _menu;
          },
          child: Scaffold(extendBody: false, body: body, bottomNavigationBar: _PillBar(index: i)),
        );
      },
    );
  }
}

/// Slim navigation rail for tablet / desktop / web.
class _SideRail extends StatelessWidget {
  final int index;
  const _SideRail({required this.index});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final social = context.watch<SocialState>();
    Widget item(int n) {
      final on = n == index;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Tooltip(
          message: tr(_dests[n].label),
          preferBelow: false,
          // No animation and no focus / hover ink, so only the current tab is ever highlighted,
          // even when someone clicks through the tabs quickly.
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            canRequestFocus: false,
            hoverColor: Colors.transparent,
            highlightColor: Colors.transparent,
            onTap: () => shellTab.value = n,
            child: Container(
              width: 64,
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(color: on ? C.primary : Colors.transparent, borderRadius: BorderRadius.circular(18)),
              child: Column(children: [
                Icon(on ? _dests[n].active : _dests[n].icon, color: on ? C.on : C.iconSoft, size: 24),
                const SizedBox(height: 4),
                Text(tr(_dests[n].label), style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: on ? C.on : C.muted)),
              ]),
            ),
          ),
        ),
      );
    }

    return Container(
      width: 88,
      decoration: BoxDecoration(color: C.card, border: Border(right: BorderSide(color: C.line))),
      child: SafeArea(
        // Scrolls on short windows (e.g. a laptop at 700 px) instead of overflowing.
        child: LayoutBuilder(builder: (context, box) => SingleChildScrollView(
          child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight),
          child: IntrinsicHeight(
        child: Column(children: [
          const SizedBox(height: 16),
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => shellTab.value = 0,
            child: Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(color: C.primary, borderRadius: BorderRadius.circular(15)),
              child: Icon(Icons.travel_explore_rounded, color: C.on, size: 26),
            ),
          ),
          const SizedBox(height: 18),
          Tooltip(
            message: tr('Share a moment'),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => go(context, const CreatePostScreen()),
              child: Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: C.primary, width: 1.5)),
                child: Icon(Icons.add_rounded, color: C.icon),
              ),
            ),
          ),
          const SizedBox(height: 18),
          for (var n = 0; n < _dests.length; n++) item(n),
          const Spacer(),
          CircleAction(Icons.explore_rounded, () => go(context, const WayloScreen()), tooltip: 'Waylo'),
          const SizedBox(height: 10),
          CircleAction(Icons.search_rounded, () => go(context, const GlobalSearchScreen()), tooltip: tr('Search')),
          const SizedBox(height: 10),
          CircleAction(Icons.chat_bubble_rounded, () => go(context, const MessagesScreen()), badge: social.unreadChats, tooltip: tr('Messages')),
          const SizedBox(height: 10),
          CircleAction(Icons.notifications_rounded, () => go(context, const NotificationsScreen()), badge: s.unread, tooltip: tr('Notifications')),
          const SizedBox(height: 14),
          InkWell(
            customBorder: const CircleBorder(),
            onTap: () => go(context, TravelerProfileScreen(traveler: me(s))),
            child: Avatar(s.avatarSeed, name: s.name, radius: 20),
          ),
          const SizedBox(height: 18),
        ]),
        ),
        ),
        )),
      ),
    );
  }
}

/// The signed-in user as a [Traveler], so their profile uses the same screen as everyone else's.
Traveler me(AppState s) => Traveler(
      id: meId,
      name: s.name.isEmpty ? 'Traveler' : s.name,
      seed: s.avatarSeed,
      handle: s.username ?? s.email.split('@').first,
      home: s.home,
      bio: s.bio,
      countries: s.countries,
      cover: s.coverUrl,
      followers: s.followers,
      following: s.followingCount,
      trips: s.tripCount,
      placesVisited: s.placesVisited,
      visitedCountries: s.visitedCountries,
    );

/// Floating pill navigation for phones: Home, Explore, create post, Watch, Menu.
/// Trips lives inside Menu here, so Menu stays highlighted while it is open.
class _PillBar extends StatelessWidget {
  final int index;
  const _PillBar({required this.index});

  @override
  Widget build(BuildContext context) {
    Widget tab(int n) {
      final on = n == (index == _trips ? _menu : index);
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          label: tr(_dests[n].label),
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            canRequestFocus: false,
            highlightColor: Colors.transparent,
            onTap: () => shellTab.value = n,
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(on ? _dests[n].active : _dests[n].icon, color: on ? C.icon : C.iconSoft, size: 24),
              const SizedBox(height: 3),
              Container(
                width: on ? 18 : 0,
                height: 3,
                decoration: BoxDecoration(color: C.primary, borderRadius: BorderRadius.circular(2)),
              ),
            ]),
          ),
        ),
      );
    }

    return SafeArea(
      top: false,
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            child: Container(
              height: 64,
              decoration: BoxDecoration(
                color: C.bar,
                borderRadius: BorderRadius.circular(32),
                border: Border.all(color: C.line),
                boxShadow: [BoxShadow(color: Color(isLight ? 0x1F000000 : 0x66000000), blurRadius: 24, offset: Offset(0, 8))],
              ),
              child: Row(children: [
                tab(0),
                tab(1),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Material(
                    color: C.primary,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => go(context, const CreatePostScreen()),
                      child: SizedBox(width: 50, height: 50, child: Icon(Icons.add_rounded, color: C.on, size: 28)),
                    ),
                  ),
                ),
                tab(2),
                tab(_menu),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
