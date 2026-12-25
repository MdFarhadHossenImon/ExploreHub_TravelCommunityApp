import 'dart:async';

import 'package:flutter/material.dart';
import '../core/i18n.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show OAuthProvider, AuthException;
import 'package:url_launcher/url_launcher.dart';

import '../core/env.dart';
import '../core/responsive.dart';
import '../core/theme.dart';
import '../data/backend.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/personal_fields.dart';
import 'shell.dart';

/// Signs the user in, loads their data and opens the app.
Future<void> _enterApp(BuildContext context) async {
  final state = context.read<AppState>();
  await state.onSignedIn();
  if (context.mounted) goRoot(context, const Shell());
}

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: C.bg,
        body: SafeArea(
          child: Constrained(
            maxWidth: 440,
            child: ListView(padding: const EdgeInsets.all(24), children: [
              const SizedBox(height: 56),
              Text('explorehub', textAlign: TextAlign.center, style: TextStyle(color: C.primary, fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: -1)),
              const SizedBox(height: 48),
              PrimaryButton('Log In', onPressed: () => go(context, const LoginScreen())),
              const SizedBox(height: 12),
              PrimaryButton('Sign Up', outlined: true, onPressed: () => go(context, const SignupScreen())),
              const SocialButtons(),
              const SizedBox(height: 16),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(tr("Don't have an account? "), style: TextStyle(color: C.muted, fontSize: 13)),
                GestureDetector(
                  onTap: () => go(context, const SignupScreen()),
                  child: Text(tr('Register'), style: TextStyle(color: C.primary, fontSize: 13)),
                ),
              ]),
            ]),
          ),
        ),
      );
}

class _OrDivider extends StatelessWidget {
  const _OrDivider();
  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Row(children: [
          Expanded(child: Divider()),
          Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: Text(tr('Or'), style: TextStyle(color: C.muted))),
          Expanded(child: Divider()),
        ]),
      );
}

/// "By creating an account you agree…" with links to both documents.
class LegalNote extends StatelessWidget {
  const LegalNote({super.key});

  @override
  Widget build(BuildContext context) {
    Widget link(String label, String url) => TextButton(
          style: TextButton.styleFrom(visualDensity: VisualDensity.compact, textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          onPressed: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
          child: Text(tr(label)),
        );
    return Column(children: [
      Text(tr('By creating an account you agree to our Terms of Service and Privacy Policy.'), textAlign: TextAlign.center, style: TextStyle(color: C.muted, fontSize: 11.5)),
      Wrap(alignment: WrapAlignment.center, children: [link('Terms of Service', Env.termsUrl), link('Privacy Policy', Env.privacyUrl)]),
    ]);
  }
}

/// Google, Apple and Facebook. Only the ones switched on in Supabase are shown.
/// Apple is required on iOS whenever other social logins are offered.
class SocialButtons extends StatefulWidget {
  const SocialButtons({super.key});
  @override
  State<SocialButtons> createState() => _SocialButtonsState();
}

class _SocialButtonsState extends State<SocialButtons> {
  static Set<String>? _known;
  Set<String> _on = Backend.on ? (_known ?? const {}) : const {'google', 'apple', 'facebook'};

  @override
  void initState() {
    super.initState();
    if (!Backend.on || _known != null) return;
    Backend.socialProviders().then((p) {
      _known = p;
      if (mounted) setState(() => _on = p);
    }).catchError((_) {}); // offline: email sign-in stays available
  }

  Future<void> _social(BuildContext c, OAuthProvider provider) async {
    if (!Backend.on) {
      c.read<AppState>().login('traveler@explorehub.app'); // demo mode
      goRoot(c, const Shell());
      return;
    }
    try {
      await Backend.oauth(provider); // opens the browser; main.dart finishes the sign-in on return
    } catch (e) {
      if (c.mounted) toast(c, errText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget btn(String label, Widget icon, OAuthProvider p) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: SizedBox(
            height: 48,
            width: double.infinity,
            child: OutlinedButton(
              onPressed: () => _social(context, p),
              style: OutlinedButton.styleFrom(
                foregroundColor: C.ink,
                backgroundColor: C.card,
                side: BorderSide(color: C.line),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [icon, const SizedBox(width: 10), Text(tr(label))]),
            ),
          ),
        );
    if (!_on.any(const {'google', 'apple', 'facebook'}.contains)) return const SizedBox.shrink();
    return Column(children: [
      const _OrDivider(),
      if (_on.contains('google')) btn('Continue with Google', const Text('G', style: TextStyle(color: Color(0xFFDB4437), fontWeight: FontWeight.w800, fontSize: 20)), OAuthProvider.google),
      if (_on.contains('apple')) btn('Continue with Apple', Icon(Icons.apple, color: C.ink), OAuthProvider.apple),
      if (_on.contains('facebook')) btn('Continue with Facebook', const Icon(Icons.facebook, color: Color(0xFF1877F2)), OAuthProvider.facebook),
    ]);
  }
}

String? _email(String? v) => (v == null || !v.contains('@') || !v.contains('.')) ? 'Enter a valid email address' : null;
String? _pass(String? v) => (v == null || v.length < 8) ? 'Use at least 8 characters' : null;

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email0 = TextEditingController();
  final _pass0 = TextEditingController();
  bool _remember = true;
  bool _busy = false;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      if (Backend.on) {
        try {
          await Backend.signIn(_email0.text.trim(), _pass0.text);
        } on AuthException catch (e) {
          if (!e.message.toLowerCase().contains('not confirmed')) rethrow;
          // Account exists but the email was never verified: send a fresh code and ask for it.
          try {
            await Backend.resendSignupCode(_email0.text.trim());
          } catch (_) {}
          if (mounted) {
            toast(context, tr('Verify your email first. We sent you a new 6-digit code.'));
            go(context, OtpScreen(email: _email0.text.trim()));
          }
          return;
        }
        if (mounted) await _enterApp(context);
      } else {
        context.read<AppState>().login(_email0.text.trim());
        goRoot(context, const Shell());
      }
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _email0.dispose();
    _pass0.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScreenScaffold(
        title: tr('Log In'),
        maxWidth: 440,
        body: Form(
          key: _form,
          child: ListView(padding: const EdgeInsets.all(20), children: [
            const SizedBox(height: 12),
            LabeledField('Email', 'Text your email', controller: _email0, keyboard: TextInputType.emailAddress, validator: _email),
            LabeledField('Password', 'Text your password', controller: _pass0, obscure: true, validator: _pass),
            Row(children: [
              Checkbox(value: _remember, activeColor: C.ok, onChanged: (v) => setState(() => _remember = v ?? false)),
              Text(tr('Remember me'), style: TextStyle(fontSize: 12)),
              const Spacer(),
              GestureDetector(
                onTap: () => go(context, const ForgotScreen()),
                child: Text(tr('Forgot password?'), style: TextStyle(color: C.muted, fontSize: 12)),
              ),
            ]),
            const SizedBox(height: 16),
            PrimaryButton(_busy ? 'Please wait...' : 'Log In', onPressed: _busy ? null : _submit),
            const SocialButtons(),
          ]),
        ),
      );
}

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});
  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email0 = TextEditingController();
  final _pass0 = TextEditingController();
  final _confirm = TextEditingController();
  String? _gender;
  DateTime? _birth;
  bool _busy = false, _tried = false;

  Future<void> _submit() async {
    setState(() => _tried = true);
    final ok = _form.currentState!.validate();
    if (!ok || _gender == null || _birth == null) return;
    final mail = _email0.text.trim();
    final name = _name.text.trim();
    if (!Backend.on) {
      context.read<AppState>().updateName(name);
      go(context, OtpScreen(email: mail));
      return;
    }
    setState(() => _busy = true);
    try {
      final res = await Backend.signUp(mail, _pass0.text, details: {
        'name': name,
        'gender': _gender!,
        'phone': normalPhone(_phone.text),
        'birth_date': _birth!.toIso8601String().substring(0, 10),
      });
      if (!mounted) return;
      if (res.session != null) {
        await _enterApp(context); // email confirmation is switched off in your project
      } else {
        go(context, OtpScreen(email: mail)); // a 6-digit code was emailed
      }
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email0.dispose();
    _pass0.dispose();
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScreenScaffold(
        title: tr('Sign Up'),
        maxWidth: 440,
        body: Form(
          key: _form,
          child: ListView(padding: const EdgeInsets.all(20), children: [
            const SizedBox(height: 12),
            LabeledField('Full name', 'Your name', controller: _name, validator: (v) => (v ?? '').trim().length < 2 ? tr('Enter your name') : null),
            PersonalFields(
              gender: _gender,
              onGender: (g) => setState(() => _gender = g),
              phone: _phone,
              birth: _birth,
              onBirth: (d) => setState(() => _birth = d),
              showErrors: _tried,
            ),
            LabeledField('Email', 'Text your email', controller: _email0, keyboard: TextInputType.emailAddress, validator: _email),
            LabeledField('Password', 'At least 8 characters', controller: _pass0, obscure: true, validator: _pass),
            LabeledField('Confirm password', 'Text your password again',
                controller: _confirm, obscure: true, validator: (v) => v != _pass0.text ? 'Passwords do not match' : null),
            const SizedBox(height: 8),
            PrimaryButton(_busy ? 'Please wait...' : 'Create account', onPressed: _busy ? null : _submit),
            const SizedBox(height: 10),
            const LegalNote(),
            const SocialButtons(),
          ]),
        ),
      );
}

class ForgotScreen extends StatefulWidget {
  const ForgotScreen({super.key});
  @override
  State<ForgotScreen> createState() => _ForgotScreenState();
}

class _ForgotScreenState extends State<ForgotScreen> {
  final _form = GlobalKey<FormState>();
  final _email0 = TextEditingController();
  bool _busy = false;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final mail = _email0.text.trim();
    if (Backend.on) {
      setState(() => _busy = true);
      try {
        await Backend.sendResetCode(mail);
      } catch (e) {
        if (mounted) toast(context, errText(e));
        if (mounted) setState(() => _busy = false);
        return;
      }
      if (mounted) setState(() => _busy = false);
    }
    if (mounted) go(context, OtpScreen(email: mail, resetFlow: true));
  }

  @override
  void dispose() {
    _email0.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScreenScaffold(
        title: tr('Forgot Password'),
        maxWidth: 440,
        body: Form(
          key: _form,
          child: ListView(padding: const EdgeInsets.all(20), children: [
            const SizedBox(height: 12),
            Text(tr('Enter the email associated with your account and we will send an email with a code to reset your password.'),
                style: TextStyle(color: C.muted, fontSize: 13, height: 1.5)),
            const SizedBox(height: 24),
            LabeledField('Email', 'Text your email', controller: _email0, keyboard: TextInputType.emailAddress, validator: _email),
            const SizedBox(height: 8),
            PrimaryButton(_busy ? 'Please wait...' : 'Confirm', onPressed: _busy ? null : _submit),
          ]),
        ),
      );
}

class OtpScreen extends StatefulWidget {
  final String email;
  final bool resetFlow;
  const OtpScreen({super.key, required this.email, this.resetFlow = false});
  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final _code = TextEditingController();
  Timer? _timer;
  int _left = 57;
  bool _busy = false;
  bool _verified = false;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _left = 57;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_left == 0) {
        t.cancel();
      } else if (mounted) {
        setState(() => _left--);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (widget.resetFlow) Backend.resettingWithCode = false;
    _code.dispose();
    super.dispose();
  }

  Future<void> _resend() async {
    setState(_startTimer);
    if (!Backend.on) return;
    try {
      widget.resetFlow ? await Backend.sendResetCode(widget.email) : await Backend.resendSignupCode(widget.email);
      if (mounted) toast(context, tr('A new code is on its way'));
    } catch (e) {
      if (mounted) toast(context, errText(e));
    }
  }

  Future<void> _verify() async {
    if (_code.text.length != 6) return toast(context, tr('Enter the 6-digit code'));
    setState(() => _busy = true);
    try {
      if (Backend.on) {
        // A code works only once, so do not send it again if the person cancelled the password step.
        if (!_verified) {
          Backend.resettingWithCode = widget.resetFlow;
          await Backend.verifyOtp(widget.email, _code.text, recovery: widget.resetFlow);
          _verified = true;
        }
        if (widget.resetFlow) {
          if (!mounted) return;
          if (!await askNewPassword(context, Backend.updatePassword)) {
            if (mounted) toast(context, tr('Password not changed. Press Confirm to try again.'));
            return;
          }
          if (mounted) toast(context, tr('Password updated'));
        }
        if (mounted) await _enterApp(context);
      } else if (widget.resetFlow) {
        if (await askNewPassword(context, (_) async {}) && mounted) {
          goRoot(context, const LoginScreen());
          toast(context, tr('Password updated. Log in with your new password.'));
        }
      } else {
        context.read<AppState>().login(widget.email);
        goRoot(context, const Shell());
      }
    } catch (e) {
      if (mounted) toast(context, errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mm = (_left ~/ 60).toString().padLeft(2, '0');
    final ss = (_left % 60).toString().padLeft(2, '0');
    return ScreenScaffold(
      title: tr('Verify your email'),
      maxWidth: 440,
      body: ListView(padding: const EdgeInsets.all(20), children: [
        const SizedBox(height: 12),
        Text(
          !Backend.on
              ? 'Enter the code sent to ${widget.email}. (Demo: any 6 digits work.)'
              : widget.resetFlow
                  ? 'We sent a 6-digit code to ${widget.email}. Enter it below to set a new password. Check your spam folder if you do not see it.'
                  : 'We sent a 6-digit code to ${widget.email}. Enter it below to activate your account. Check your spam folder if you do not see it.',
          style: TextStyle(color: C.muted, fontSize: 13, height: 1.5),
        ),
        const SizedBox(height: 32),
        TextField(
          controller: _code,
          autofocus: true,
          maxLength: 6,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 28, letterSpacing: 18, fontWeight: FontWeight.w500),
          decoration: InputDecoration(
            counterText: '',
            hintText: '------',
            filled: false,
            border: UnderlineInputBorder(),
            enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: C.line, width: 2)),
            focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: C.primary, width: 2)),
          ),
        ),
        const SizedBox(height: 20),
        Center(
          child: _left > 0
              ? Text(trf('Resend in {0}:{1}', [mm, ss]), style: TextStyle(color: C.primary, fontWeight: FontWeight.w500))
              : TextButton(onPressed: _resend, child: Text(tr('Resend code'))),
        ),
        const SizedBox(height: 16),
        PrimaryButton(_busy ? 'Please wait...' : 'Confirm', onPressed: _busy ? null : _verify),
      ]),
    );
  }
}

/// Asks for a new password (at least 8 characters) and passes it to [save]. Stays open and shows
/// the reason if saving fails. Returns true once saved, false if cancelled.
Future<bool> askNewPassword(BuildContext context, Future<void> Function(String) save) async =>
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _NewPasswordDialog(save),
    ) ??
    false;

class _NewPasswordDialog extends StatefulWidget {
  final Future<void> Function(String) save;
  const _NewPasswordDialog(this.save);
  @override
  State<_NewPasswordDialog> createState() => _NewPasswordDialogState();
}

class _NewPasswordDialogState extends State<_NewPasswordDialog> {
  final _pw = TextEditingController();
  String? _error;
  bool _busy = false;

  Future<void> _save() async {
    if (_busy) return;
    if (_pw.text.length < 8) return setState(() => _error = tr('At least 8 characters'));
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.save(_pw.text);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = errText(e);
        });
      }
    }
  }

  @override
  void dispose() {
    _pw.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(tr('Create a new password')),
        content: TextField(
          controller: _pw,
          obscureText: true,
          autofocus: true,
          onSubmitted: (_) => _save(),
          decoration: InputDecoration(hintText: tr('At least 8 characters'), errorText: _error, errorMaxLines: 3),
        ),
        actions: [
          TextButton(onPressed: _busy ? null : () => Navigator.pop(context, false), child: Text(tr('Cancel'))),
          FilledButton(onPressed: _busy ? null : _save, child: Text(tr('Save password'))),
        ],
      );
}
