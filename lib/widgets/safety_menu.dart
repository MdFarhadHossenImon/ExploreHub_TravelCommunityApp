import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/i18n.dart';
import '../core/theme.dart';
import '../data/social.dart';
import '../state/app_state.dart';
import '../state/social_state.dart';

/// ••• menu with Report and Block for a traveler. Used on profiles, chats and stories.
class SafetyMenu extends StatelessWidget {
  final Traveler traveler;
  final Color? color;
  final VoidCallback? onBlocked;
  const SafetyMenu(this.traveler, {super.key, this.color, this.onBlocked});

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
        tooltip: tr('Report or block'),
        icon: Icon(Icons.more_vert_rounded, color: color ?? C.iconSoft),
        onSelected: (v) => v == 'report' ? _report(context) : _block(context),
        itemBuilder: (_) => [
          PopupMenuItem(value: 'report', child: Text(tr('Report user'))),
          PopupMenuItem(value: 'block', child: Text(tr('Block user'))),
        ],
      );

  Future<void> _report(BuildContext context) async {
    final s = context.read<AppState>();
    final reason = await showDialog<String>(
      context: context,
      builder: (c) => SimpleDialog(title: Text(tr('Report user')), children: [
        for (final r in const ['Spam or scam', 'Nudity or sexual content', 'Hate or harassment', 'Violence', 'Pretending to be someone else', 'Under 13 years old', 'Something else'])
          SimpleDialogOption(onPressed: () => Navigator.pop(c, r), child: Text(tr(r))),
      ]),
    );
    if (reason != null) await s.reportUser(traveler.id, reason);
  }

  Future<void> _block(BuildContext context) async {
    final s = context.read<AppState>();
    final social = context.read<SocialState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(trf('Block {0}?', [traveler.name])),
        content: Text(tr('You will no longer see their posts or chat with them.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('Block'))),
        ],
      ),
    );
    if (ok != true) return;
    if (await s.blockTraveler(traveler.id, traveler.name)) {
      social.hideTraveler(traveler.id);
      if (context.mounted) onBlocked?.call();
    }
  }
}
