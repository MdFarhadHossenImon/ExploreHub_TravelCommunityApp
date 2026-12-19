import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import '../screens/shell.dart';
import 'env.dart';

/// Web addresses for the main tabs: #/feed, #/explore, #/watch, #/trips, #/menu.
/// Switching tabs adds a browser history entry, so Back / Forward move between tabs
/// and a link like .../#/watch opens straight on that tab.
const tabPaths = ['feed', 'explore', 'watch', 'trips', 'menu'];

int? tabFromPath(String path) {
  final first = path.split('/').where((x) => x.isNotEmpty).firstOrNull ?? '';
  final i = tabPaths.indexOf(first.trim().toLowerCase());
  return i < 0 ? null : i;
}

bool _fromBrowser = false;

void initTabUrl() {
  if (!kIsWeb) return;
  final start = tabFromPath(Uri.base.fragment);
  if (start != null) shellTab.value = start;
  WidgetsBinding.instance.addObserver(_TabUrlObserver());
  // Name the first page too, so going Back to it returns to the right tab.
  WidgetsBinding.instance.addPostFrameCallback((_) => _report(replace: true));
  shellTab.addListener(() {
    if (!_fromBrowser) _report();
  });
}

void _report({bool replace = false, bool screen = false}) {
  if (!kIsWeb) return;
  SystemNavigator.selectMultiEntryHistory();
  SystemNavigator.routeInformationUpdated(uri: Uri(path: '/${tabPaths[shellTab.value]}${screen ? '/open' : ''}'), replace: replace);
}

/// Opening a screen over a tab adds a history entry too, so the browser's Back closes
/// that screen and stays on the same tab.
class TabUrlNavObserver extends NavigatorObserver {
  @override
  void didPush(Route route, Route? previousRoute) {
    if (route is! PageRoute) return;
    // Checked after the frame: a route that replaced everything (sign-in -> app) is the first one, not a screen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (route.isActive && !route.isFirst) _report(screen: true);
    });
  }
}

class _TabUrlObserver with WidgetsBindingObserver {
  @override
  Future<bool> didPushRouteInformation(RouteInformation info) async {
    final i = tabFromPath(info.uri.path);
    if (i == null) return false;
    // Close any open screen and show that tab.
    navKey.currentState?.popUntil((r) => r.isFirst);
    _fromBrowser = true;
    shellTab.value = i;
    _fromBrowser = false;
    return true;
  }
}
