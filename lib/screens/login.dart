import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'railway.dart' show Landscape;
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
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final fieldColor =
        Color.alphaBlend(colors.primary.withAlpha(13), colors.surface);
    final outline = OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: colors.onSurface.withAlpha(23)));
    final card = Theme(
        data: theme.copyWith(
            inputDecorationTheme: theme.inputDecorationTheme.copyWith(
                filled: true,
                fillColor: fieldColor,
                prefixIconColor: colors.primary,
                enabledBorder: outline,
                border: outline,
                focusedBorder: outline.copyWith(
                    borderSide:
                        BorderSide(color: colors.primary, width: 1.6)))),
        child: Container(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 8),
            decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: colors.onSurface.withAlpha(18)),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withAlpha(
                          theme.brightness == Brightness.dark ? 45 : 14),
                      blurRadius: 26,
                      offset: const Offset(0, 10))
                ]),
            child: fields()));
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= 800;
      final height = MediaQuery.sizeOf(context).height;
      if (wide) {
        return Row(children: [
          const Expanded(child: _Arrival(wide: true)),
          SizedBox(
              width: box.maxWidth * .50,
              child: SafeArea(
                  child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: Center(
                          child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 444),
                              child: card)))))
        ]);
      }
      final top = MediaQuery.paddingOf(context).top;
      final banner = (height * .25).clamp(146.0, 242.0) + top;
      return SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Stack(children: [
            Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: banner + 48,
                child: const AnnotatedRegion<SystemUiOverlayStyle>(
                    value: SystemUiOverlayStyle.light, child: _Arrival())),
            SafeArea(
                top: false,
                child: Padding(
                    padding: EdgeInsets.fromLTRB(14, banner, 14, 18),
                    child: Center(
                        child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 480),
                            child: card))))
          ]));
    });
  }

  Widget fields() => Form(
        key: form,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (AuthStore.isDemo)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    'LOCAL DEMO  •  THIS DEVICE ONLY',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.35,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
              Row(children: [
                Expanded(
                    child: Text(
                        reset
                            ? 'Reset password'
                            : signup
                                ? 'Create account'
                                : 'Welcome back',
                        style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -.95))),
                const SizedBox(width: 10),
                Image.asset('assets/images/sleeping_fox.png',
                    width: 54, height: 38, cacheWidth: 180, fit: BoxFit.contain)
              ]),
              if (reset || AuthStore.isDemo) ...[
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
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 14),
                ),
              ],
              const SizedBox(height: 18),
              if (signup && AuthStore.useSupabase) ...[
                IdentityFields(key: identityKey, enabled: !busy),
                TextFormField(
                    controller: username,
                    enabled: !busy,
                    maxLength: 30,
                    validator: PrivateProfile.validateName,
                    decoration: const InputDecoration(
                        labelText: 'Username', prefixText: '@')),
                Text(
                    'Optional details stay on this device until you confirm them after signing in.',
                    style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant)),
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
                  Wrap(
                      alignment: codes
                          ? WrapAlignment.spaceBetween
                          : WrapAlignment.end,
                      children: [
                        if (codes && !signup && !reset)
                          TextButton(
                              onPressed: busy
                                  ? null
                                  : () {
                                      final address =
                                          email.text.trim().toLowerCase();
                                      if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                          .hasMatch(address)) {
                                        setState(() => error =
                                            'Enter a valid email address.');
                                        return;
                                      }
                                      run(() =>
                                          confirm(address, recovery: false));
                                    },
                              child: const Text('Verify email')),
                        TextButton(
                            onPressed:
                                busy ? null : () => mode(false, recover: true),
                            child: const Text('Forgot password?'))
                      ]),
              ],
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Text(error!,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error)),
                ),
              SizedBox(height: !signup && !reset && !AuthStore.isDemo ? 4 : 18),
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
                const _Perforation(),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      side: BorderSide(
                          color: Theme.of(context).colorScheme.outlineVariant),
                      foregroundColor: Theme.of(context).colorScheme.onSurface,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16))),
                  onPressed: busy
                      ? null
                      : () => run(() async {
                            email.clear();
                            return 'Guest';
                          }),
                  icon:
                      const Icon(Icons.confirmation_number_outlined, size: 20),
                  label: const Text('Continue as guest'),
                ),
                const SizedBox(height: 5),
                Text('Guests share one local list on this device.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant)),
              ],
              if (!reset &&
                  !signup &&
                  (AuthStore.isDemo || auth.supportsGoogle)) ...[
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.onSurface,
                    minimumSize: const Size(0, 52),
                    side: BorderSide(
                        color: Theme.of(context).colorScheme.outlineVariant),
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
                    foregroundColor: Theme.of(context).colorScheme.primary,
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

  Widget primary(String label, VoidCallback action) {
    final c = Theme.of(context).colorScheme;
    return FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: c.primary,
        foregroundColor: c.onPrimary,
        minimumSize: const Size(double.infinity, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
    );
  }
}

class _Arrival extends StatelessWidget {
  const _Arrival({this.wide = false});
  final bool wide;
  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).scaffoldBackgroundColor;
    return RepaintBoundary(
        child: Stack(fit: StackFit.expand, children: [
      if (wide)
        Image.asset(sky, fit: BoxFit.cover, alignment: const Alignment(.45, 0))
      else
        const Landscape(station: true),
      DecoratedBox(
          decoration: BoxDecoration(
              gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [
            0,
            .38,
            .76,
            1
          ],
                  colors: [
            Colors.black26,
            Colors.transparent,
            const Color(0xb20c071e),
            wide ? const Color(0xe00d071c) : base
          ]))),
      Positioned(
          left: wide ? 44 : 26,
          right: 22,
          bottom: wide ? 56 : 60,
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Row(children: [
                  Icon(Icons.train_rounded, size: 15, color: Colors.white),
                  SizedBox(width: 7),
                  Flexible(
                      child: Text('YUME STATION',
                          style: TextStyle(
                              fontSize: 10,
                              letterSpacing: 2.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white)))
                ]),
                const SizedBox(height: 4),
                FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text.rich(
                        const TextSpan(text: 'Yume', children: [
                          TextSpan(
                              text: 'Hub',
                              style: TextStyle(color: Color(0xffe0caff)))
                        ]),
                        style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -2,
                            height: 1.04,
                            fontSize: wide ? 64 : 43,
                            shadows: const [
                              Shadow(blurRadius: 14, color: Colors.black54)
                            ])))
              ]))
    ]));
  }
}

class _Perforation extends StatelessWidget {
  const _Perforation();
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final line = theme.colorScheme.onSurface.withAlpha(55);
    return SizedBox(
        height: 42,
        child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Row(children: [
                for (final end in [false, true]) ...[
                  if (end)
                    Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Text('OR',
                            style: TextStyle(
                                color: theme.colorScheme.onSurfaceVariant,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.6))),
                  Expanded(
                      child: LayoutBuilder(
                          builder: (_, bounds) => Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    for (int i = 0;
                                        i < bounds.maxWidth ~/ 9;
                                        i++)
                                      Container(
                                          width: 5, height: 1, color: line)
                                  ])))
                ]
              ]),
              for (final left in [true, false])
                Positioned(
                    left: left ? -30 : null,
                    right: left ? null : -30,
                    child: Container(
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: theme.scaffoldBackgroundColor)))
            ]));
  }
}
