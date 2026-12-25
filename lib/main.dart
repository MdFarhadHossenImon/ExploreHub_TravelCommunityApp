import 'dart:async';

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'core/i18n.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthChangeEvent;

import 'core/env.dart';
import 'core/tab_url.dart';
import 'core/theme.dart';
import 'data/backend.dart';
import 'data/offline.dart';
import 'widgets/offline_banner.dart';
import 'widgets/feed_video.dart';
import 'screens/auth.dart';
import 'screens/live_share.dart';
import 'screens/shell.dart';
import 'screens/splash_onboarding.dart';
import 'state/app_state.dart';
import 'state/social_state.dart';
import 'widgets/common.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = !kPreview; // fonts are bundled in assets/google_fonts
  await loadLang();
  await loadThemeMode();
  await loadVideoPrefs();
  await Offline.init();
  await Backend.init(); // no-op in demo mode (no --dart-define keys)
  if (!Uri.base.queryParameters.containsKey('live')) initTabUrl(); // a shared live-location page has no tabs
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AppState()),
        ChangeNotifierProvider(create: (_) => SocialState()),
      ],
      child: const ExploreHubApp(),
    ),
  );
}

class ExploreHubApp extends StatefulWidget {
  const ExploreHubApp({super.key});
  @override
  State<ExploreHubApp> createState() => _ExploreHubAppState();
}

class _ExploreHubAppState extends State<ExploreHubApp> {
  StreamSubscription? _sub;
  static final String? _liveToken = () {
    final t = Uri.base.queryParameters['live'];
    return t != null && RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(t) ? t : null;
  }();

  @override
  void initState() {
    super.initState();
    appTheme.addListener(_repaint);
    if (!Backend.on) return;
    final state = context.read<AppState>();
    final social = context.read<SocialState>();
    // Back online: refresh everything that was shown from the saved copy.
    Offline.onReconnect = () {
      if (Backend.user == null) return;
      state.pullRefresh();
      social.load();
    };
    _sub = Backend.authChanges.listen((e) async {
      final ctx = navKey.currentContext;
      // Load buddies, chats, groups, trips and stories whenever a session starts.
      if ((e.event == AuthChangeEvent.initialSession || e.event == AuthChangeEvent.signedIn || e.event == AuthChangeEvent.passwordRecovery) &&
          e.session != null) {
        social.load();
      }
      if (e.event == AuthChangeEvent.signedOut) social.clear();
      // Opened the password reset link from the email: ask for the new password right away.
      if (e.event == AuthChangeEvent.passwordRecovery && !Backend.resettingWithCode) {
        await SplashScreen.done;
        final top = navKey.currentContext;
        if (top != null && top.mounted && await askNewPassword(top, Backend.updatePassword)) say(tr('Password updated'));
      }
      // Returning from Google / Apple / Facebook: finish the sign-in and open the app.
      if (e.event == AuthChangeEvent.signedIn && !state.loggedIn) {
        final provider = e.session?.user.appMetadata['provider'];
        if (provider != null && provider != 'email') {
          await state.onSignedIn();
          if (navKey.currentContext != null) goRoot(navKey.currentContext!, const Shell());
        }
      }
      // Session ended elsewhere (expired / revoked): send the user back to the start.
      if (e.event == AuthChangeEvent.signedOut && state.loggedIn) {
        state.markLoggedOut();
        if (ctx != null && ctx.mounted) goRoot(ctx, const WelcomeScreen());
      }
    });
  }

  /// Light / dark switch: colours are read while building, so every built widget (const ones too)
  /// is rebuilt in place. Open screens, scroll positions and typed text are kept.
  void _repaint() {
    if (!mounted) return;
    setState(() {});
    void rebuild(Element e) {
      e.markNeedsBuild();
      e.visitChildren(rebuild);
    }

    (context as Element).visitChildren(rebuild);
  }

  @override
  void dispose() {
    appTheme.removeListener(_repaint);
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ExploreHub',
      debugShowCheckedModeBanner: false,
      navigatorKey: navKey,
      navigatorObservers: [TabUrlNavObserver()],
      scaffoldMessengerKey: messengerKey,
      theme: buildTheme(),
      themeAnimationDuration: Duration.zero,
      scrollBehavior: const _AppScroll(),
      // A live-location link (…/?live=TOKEN) opens the shared map straight away, no account needed.
      home: _liveToken != null ? LiveLinkScreen(token: _liveToken!) : const SplashScreen(),
      builder: (context, child) => Listener(onPointerUp: (_) => markUserGesture(), child: OfflineBanner(child: child!)),
    );
  }
}

/// Lets mouse and trackpad users drag side-scrolling rows (stories, chips, cards) on desktop web.
class _AppScroll extends MaterialScrollBehavior {
  const _AppScroll();
  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
        PointerDeviceKind.invertedStylus,
      };
}
