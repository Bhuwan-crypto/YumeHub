import 'dart:async';
import 'package:app_links/app_links.dart';
import '../services/cloud_auth.dart';
import 'tracker.dart';
import 'identity_fields.dart';
import '../services/profile.dart';
import 'code_dialog.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../main.dart';
import '../services/auth.dart';

class Login extends ConsumerStatefulWidget {
  final String? initialEmail;
  const Login({super.key, this.initialEmail});
  @override
  ConsumerState<Login> createState() => _LoginState();
}

class _LoginState extends ConsumerState<Login> {
  final identityKey = GlobalKey<IdentityState>();
  final username = TextEditingController();
  final form = GlobalKey<FormState>();
  final email = TextEditingController(), password = TextEditingController();
  late String? user = widget.initialEmail;
  bool signup = false, hidden = true, busy = false, reset = false;
  String? error;
  AuthStore get auth => ref.read(authProvider);

  StreamSubscription<void>? signedOut;
  StreamSubscription<Uri>? links;
  static const codes = AuthStore.useSupabase && CloudAuth.useCodes;

  void notify(String message) {
    if (mounted)
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
  }

  void handleLink(Uri uri) {
    if (!mounted || busy || user != null || !CloudAuth.accepts(uri)) return;
    run(() async {
      final message = await auth.cloud.finishLink(uri, () async {
        if (!mounted) return null;
        final fields = await showDialog<({String code, String password})>(
            context: context,
            builder: (_) =>
                const CodeDialog(recovery: true, passwordOnly: true));
        return fields?.password;
      });
      notify(message);
      return null;
    });
  }

  @override
  void initState() {
    super.initState();
    if (AuthStore.useSupabase) {
      if (!codes) {
        links = AppLinks().uriLinkStream.listen(handleLink,
            onError: (Object _) => notify('Could not open the email link.'));
      }
      signedOut = auth.cloud.signOutEvents.listen((_) {
        if (mounted && user != null && user != 'Guest') {
          Navigator.of(context).popUntil((route) => route.isFirst);
          setState(() => user = null);
        }
      }, onError: (Object _) {
        // A temporary refresh failure must not interrupt offline tracking.
      });
    }
  }

  @override
  void dispose() {
    links?.cancel();
    signedOut?.cancel();
    username.dispose();
    email.dispose();
    password.dispose();
    super.dispose();
  }

  void mode(bool create, {bool recover = false}) {
    if (busy) return;
    form.currentState?.reset();
    setState(() {
      username.clear();
      signup = create;
      reset = recover;
      password.clear();
      hidden = true;
      error = null;
    });
  }

  Future<void> run(Future<String?> Function() action) async {
    if (busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final next = await action();
      if (!mounted) return;
      password.clear();
      setState(() {
        user = next;
        hidden = true;
        signup = false;
        reset = false;
      });
    } catch (e) {
      if (mounted) setState(() => error = describeError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<String?> confirm(String address, {required bool recovery}) async {
    final fields = await showDialog<({String code, String password})>(
        context: context, builder: (_) => CodeDialog(recovery: recovery));
    if (fields == null) return null;
    if (!recovery) return auth.cloud.verify(address, fields.code);
    await auth.cloud.changePassword(address, fields.code, fields.password);
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Password updated. Sign in with your new password.')));
    return null;
  }

  void submit() {
    if (!form.currentState!.validate()) return;
    final address = email.text.trim().toLowerCase();
    run(() async {
      if (reset) {
        await auth.reset(address);
        if (codes) {
          if (mounted) await confirm(address, recovery: true);
          return null;
        }
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'If the account exists, check your email for a reset link.',
              ),
            ),
          );
        return null;
      }
      final details = signup && AuthStore.useSupabase
          ? identityKey.currentState?.profile(username.text, '')
          : null;
      final result = await auth.submit(address, password.text, signup);
      final uid = auth.cloud.signupId;
      if (details != null && uid != null) {
        try {
          await details.stage(auth.cloud.host, uid);
        } catch (_) {
          notify('Add your details from Profile after sign-in.');
        }
      }
      username.clear();
      if (result == null && mounted) {
        if (codes) return confirm(address, recovery: false);
        notify(
            'Open the confirmation link in your email on this phone, then sign in.');
      }
      return result;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (user != null)
      return ScaffoldMessenger(
        child: Tracker(
          email: user!,
          onLogout: () async {
            if (user != 'Guest') await auth.logout();
            if (mounted) {
              email.clear();
              setState(() => user = null);
            }
          },
        ),
      );
    // A single scrolling column stays usable with the keyboard open.
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= 800;
        final hero = Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              sky,
              fit: BoxFit.cover,
              alignment: const Alignment(.48, 0),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: const [Color(0x220b0b14), Color(0x000b0b14), night],
                  stops: [0, wide ? 0.48 : 0.4, 1],
                ),
              ),
            ),
            DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0x990b0b14), Colors.transparent],
                ),
              ),
            ),
            Positioned(
              left: wide ? 42 : 24,
              bottom: wide ? 50 : 12,
              right: 12,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: purple.withValues(alpha: .4),
                          blurRadius: 24,
                        ),
                      ],
                    ),
                    child: ClipOval(
                      child: Image.asset(fox, width: wide ? 104 : 70),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text.rich(
                    TextSpan(
                      text: 'Yume',
                      children: const [
                        TextSpan(
                          text: 'Hub',
                          style: TextStyle(color: Color(0xffb99bff)),
                        ),
                      ],
                    ),
                    style: TextStyle(
                      fontSize: wide ? 52 : 34,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -1.4,
                      height: 1.12,
                    ),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'Watch. Read. Track.',
                    style: TextStyle(
                      fontSize: 14,
                      letterSpacing: 1.2,
                      color: Color(0xffded3f9),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
        final card = Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 485),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                wide ? 40 : 24,
                20,
                wide ? 40 : 24,
                26,
              ),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                child: fields(),
              ),
            ),
          ),
        );
        if (wide)
          return Row(
            children: [
              Expanded(child: hero),
              SizedBox(
                width: box.maxWidth * .48,
                child: SafeArea(child: SingleChildScrollView(child: card)),
              ),
            ],
          );
        return SingleChildScrollView(
          child: Column(
            children: [
              SizedBox(
                height: (MediaQuery.sizeOf(context).height * .32).clamp(
                  212.0,
                  350.0,
                ),
                child: hero,
              ),
              SafeArea(top: false, child: card),
            ],
          ),
        );
      },
    );
  }

  Widget fields() => Form(
        key: form,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (AuthStore.isDemo)
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    'LOCAL DEMO  •  THIS DEVICE ONLY',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.35,
                      color: cyan,
                    ),
                  ),
                ),
              Text(
                reset
                    ? 'Reset password'
                    : signup
                        ? 'Create account'
                        : 'Welcome back',
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.7,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                reset
                    ? codes
                        ? 'Enter your email to receive a reset code.'
                        : 'Enter your email to receive a reset link.'
                    : AuthStore.isDemo
                        ? 'Use a test password. Cloud sign-in is off.'
                        : signup
                            ? 'Join YumeHub with your email.'
                            : 'Sign in to your YumeHub account.',
                style: const TextStyle(color: Color(0xffb5b3c8), fontSize: 14),
              ),
              const SizedBox(height: 22),
              if (signup && AuthStore.useSupabase) ...[
                IdentityFields(key: identityKey, enabled: !busy),
                TextFormField(
                    controller: username,
                    enabled: !busy,
                    maxLength: 30,
                    validator: PrivateProfile.validateName,
                    decoration: const InputDecoration(
                        labelText: 'Username', prefixText: '@')),
                const Text(
                    'Optional details stay on this device until you confirm them after signing in.',
                    style: TextStyle(color: muted, fontSize: 12)),
                const SizedBox(height: 16)
              ],
              TextFormField(
                controller: email,
                enabled: !busy,
                keyboardType: TextInputType.emailAddress,
                autofillHints:
                    AuthStore.isDemo ? null : const [AutofillHints.email],
                textInputAction:
                    reset ? TextInputAction.done : TextInputAction.next,
                onFieldSubmitted: reset ? (_) => submit() : null,
                decoration: const InputDecoration(
                  hintText: 'Email address',
                  prefixIcon: Icon(Icons.alternate_email_rounded),
                ),
                validator: (s) =>
                    RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(s!.trim())
                        ? null
                        : 'Enter a valid email address.',
              ),
              if (!reset) ...[
                const SizedBox(height: 14),
                TextFormField(
                  controller: password,
                  enabled: !busy,
                  obscureText: hidden,
                  enableSuggestions: false,
                  autocorrect: false,
                  autofillHints: AuthStore.isDemo
                      ? null
                      : [
                          signup
                              ? AutofillHints.newPassword
                              : AutofillHints.password,
                        ],
                  onFieldSubmitted: (_) => submit(),
                  decoration: InputDecoration(
                    hintText: 'Password',
                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                    suffixIcon: IconButton(
                      tooltip: hidden ? 'Show password' : 'Hide password',
                      onPressed: () => setState(() => hidden = !hidden),
                      icon: Icon(
                        hidden
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                  validator: (s) =>
                      s!.length < 6 ? 'Use at least 6 characters.' : null,
                ),
                if (!signup && !AuthStore.isDemo)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => mode(false, recover: true),
                      child: const Text('Forgot password?'),
                    ),
                  ),
              ],
              if (codes && !signup && !reset)
                TextButton(
                    onPressed: busy
                        ? null
                        : () {
                            final address = email.text.trim().toLowerCase();
                            if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                .hasMatch(address)) {
                              setState(
                                  () => error = 'Enter a valid email address.');
                              return;
                            }
                            run(() => confirm(address, recovery: false));
                          },
                    child: const Text('Enter email verification code')),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Text(error!, style: const TextStyle(color: pink)),
                ),
              const SizedBox(height: 20),
              primary(
                reset
                    ? codes
                        ? 'Send reset code'
                        : 'Send reset link'
                    : signup
                        ? 'Create account'
                        : 'Sign in',
                submit,
              ),
              if (!signup && !reset) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  style:
                      OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                  onPressed: busy
                      ? null
                      : () => run(() async {
                            email.clear();
                            return 'Guest';
                          }),
                  icon: const Icon(Icons.person_outline_rounded),
                  label: const Text('Continue as guest'),
                ),
                const SizedBox(height: 5),
                const Text(
                    'Guest lists stay on this device and are shared by guests.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: muted)),
              ],
              if (AuthStore.isDemo || auth.supportsGoogle) ...[
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 52),
                    side: const BorderSide(color: Color(0xff44395e)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: busy
                      ? null
                      : () => run(
                            AuthStore.isDemo
                                ? () => auth.remember(AuthStore.sample)
                                : auth.googleLogin,
                          ),
                  icon: AuthStore.isDemo
                      ? const Icon(Icons.sports_esports_outlined, color: cyan)
                      : const Text(
                          'G',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 20,
                          ),
                        ),
                  label: Text(
                    AuthStore.isDemo
                        ? 'Explore demo account'
                        : 'Continue with Google',
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Center(
                child: TextButton(
                  onPressed: () => mode(!signup && !reset),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xffc4abff),
                  ),
                  child: Text(
                    reset
                        ? 'Back to sign in'
                        : signup
                            ? 'Already registered? Sign in'
                            : 'New to YumeHub? Create account',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
          ),
        ),
      );

  Widget primary(String label, VoidCallback action) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xff6741dd), purple, Color(0xffa345c3)],
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: purple.withValues(alpha: .22),
              blurRadius: 20,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Colors.transparent,
            foregroundColor: Colors.white,
            minimumSize: const Size(double.infinity, 54),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          onPressed: busy ? null : action,
          child: busy
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        label,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Icon(Icons.arrow_forward_rounded, size: 20),
                  ],
                ),
        ),
      );
}
