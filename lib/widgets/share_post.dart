import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/caret.dart';
import '../core/env.dart';
import '../core/i18n.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import '../state/social_state.dart';
import 'common.dart';
import 'rich_caption.dart' show plainText;
import 'social_widgets.dart';

/// Web link that opens this post (after signing in).
String postLink(String postId) => '${Env.webUrl}?post=$postId';

/// The words sent along with a shared post; the link comes last so apps can preview it.
String shareText(Post p) {
  final caption = plainText(p.caption).trim();
  final chars = caption.characters;
  final snippet = chars.length > 80 ? '${chars.take(80)}...' : caption;
  return '${p.userName} on ExploreHub${snippet.isEmpty ? '' : ': "$snippet"'} ${postLink(p.id)}';
}

/// Share sheet for posts and reels: re-post to your feed, send to a buddy in chat,
/// or share outside the app (WhatsApp, Facebook, any other app, or a copied link).
void sharePostSheet(BuildContext context, Post post) {
  if (post.audience != 'public') return toast(context, tr('Only public posts can be shared'));
  final original = post.shared ?? post;
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (_) => _SharePostSheet(original, context),
  );
}

class _SharePostSheet extends StatefulWidget {
  final Post post;

  /// The screen under the sheet: messages show there once the sheet has closed.
  final BuildContext host;
  const _SharePostSheet(this.post, this.host);
  @override
  State<_SharePostSheet> createState() => _SharePostSheetState();
}

class _SharePostSheetState extends State<_SharePostSheet> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _toast(String message) {
    if (widget.host.mounted) toast(widget.host, message);
  }

  /// Runs [job] straight from the tap (browsers require that), then closes the sheet.
  Future<void> _outside(Future<void> Function() job, {String? done}) async {
    final nav = Navigator.of(context);
    try {
      await job();
      if (mounted) nav.pop();
      if (done != null) _toast(tr(done));
    } catch (_) {
      if (mounted) nav.pop();
      _toast(tr('That did not work on this device. Try another option.'));
    }
  }

  Future<void> _open(String url) => _outside(() async {
        if (!await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)) throw StateError('not opened');
      });

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final social = context.read<SocialState>();
    final text = shareText(widget.post);
    final link = postLink(widget.post.id);
    final box = context.findRenderObject() as RenderBox?;
    final origin = box != null && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : null; // iPad needs an anchor
    Widget heading(String t) => Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 8),
          child: Text(tr(t), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
        );
    Widget app(IconData icon, String label, VoidCallback onTap) => Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: C.line)),
                  child: Icon(icon, color: C.primary),
                ),
                const SizedBox(height: 6),
                Text(tr(label), textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
              ]),
            ),
          ),
        );
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr('Share'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
          const SizedBox(height: 12),
          Row(children: [
            Avatar(s.avatarSeed, name: s.name, radius: 18),
            const SizedBox(width: 10),
            Expanded(child: TextField(controller: _note, inputFormatters: multiline, maxLines: 2, minLines: 1, decoration: InputDecoration(hintText: tr('Say something about this (optional)')))),
          ]),
          const SizedBox(height: 10),
          PrimaryButton('Share to my feed', icon: Icons.repeat_rounded, onPressed: () async {
            final note = _note.text.trim();
            Navigator.pop(context);
            if (await s.sharePost(widget.post, note)) _toast(tr('Shared to your feed'));
          }),
          if (social.buddyList.isNotEmpty) ...[
            heading('Send to a buddy'),
            SizedBox(
              height: 86,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                for (final t in social.buddyList)
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      social.send(social.chatWith(t), text);
                      Navigator.pop(context);
                      _toast('Sent to ${t.name.split(' ').first}');
                    },
                    child: SizedBox(
                      width: 70,
                      child: Column(children: [
                        PersonAvatar(t, radius: 24),
                        const SizedBox(height: 6),
                        Text(t.name.split(' ').first, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                      ]),
                    ),
                  ),
              ]),
            ),
          ],
          heading('Share outside ExploreHub'),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            app(Icons.chat_rounded, 'WhatsApp', () => _open('https://wa.me/?text=${Uri.encodeComponent(text)}')),
            app(Icons.facebook_rounded, 'Facebook', () => _open('https://www.facebook.com/sharer/sharer.php?u=${Uri.encodeComponent(link)}')),
            app(Icons.link_rounded, 'Copy link', () => _outside(() => Clipboard.setData(ClipboardData(text: link)), done: 'Link copied')),
            app(Icons.ios_share_rounded, 'More apps', () => _outside(() => SharePlus.instance.share(ShareParams(text: text, sharePositionOrigin: origin)))),
          ]),
        ]),
      ),
    );
  }
}
