import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'screens/themes.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'screens/login.dart';
import 'services/auth.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await restoreTheme();
  runApp(const ProviderScope(child: FirstApp()));
}

const purple = Color(0xff8B5CF6);
const night = Color(0xff0B0B14);
const panel = Color(0xff19192B);
const cyan = Color(0xff00D4FF);
const pink = Color(0xffFF4D8D);
const fox = 'assets/logos/fox.png';
const sky = 'assets/images/sky.jpg';

// Riverpod keeps one authentication service alive across screen changes.
final authProvider = Provider((ref) => AuthStore());
const _launchDuration = Duration(milliseconds: 1000);
final startupProvider = FutureProvider((ref) async {
  final results = await Future.wait([
    ref.watch(authProvider).start(),
    if (!WidgetsBinding
        .instance.platformDispatcher.accessibilityFeatures.disableAnimations)
      Future<String?>.delayed(_launchDuration, () => null),
  ]);
  return results.first;
});

Widget _press(BuildContext context, Set<WidgetState> states, Widget? child) {
  if (MediaQuery.disableAnimationsOf(context))
    return child ?? const SizedBox.shrink();
  final down = states.contains(WidgetState.pressed);
  return AnimatedScale(
      scale: down ? 0.93 : 1,
      duration: Duration(milliseconds: down ? 85 : 260),
      curve: down ? Curves.easeOut : Curves.easeOutBack,
      child: child);
}

class FirstApp extends StatelessWidget {
  const FirstApp({super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<StationTheme>(
      valueListenable: themeChoice,
      builder: (context, palette, _) => MaterialApp(
            title: 'YumeHub',
            debugShowCheckedModeBanner: false,
            themeAnimationDuration:
                MediaQuery.maybeOf(context)?.disableAnimations == true
                    ? Duration.zero
                    : const Duration(milliseconds: 480),
            themeAnimationCurve: Curves.easeInOutCubicEmphasized,
            theme: ThemeData(
              colorScheme: palette.scheme,
              filledButtonTheme: const FilledButtonThemeData(
                  style: ButtonStyle(foregroundBuilder: _press)),
              outlinedButtonTheme: const OutlinedButtonThemeData(
                  style: ButtonStyle(foregroundBuilder: _press)),
              textButtonTheme: const TextButtonThemeData(
                  style: ButtonStyle(foregroundBuilder: _press)),
              iconButtonTheme: const IconButtonThemeData(
                  style: ButtonStyle(foregroundBuilder: _press)),
              scaffoldBackgroundColor: palette.background,
              appBarTheme: AppBarTheme(
                  backgroundColor: palette.background,
                  foregroundColor: palette.ink,
                  elevation: 0,
                  scrolledUnderElevation: 0),
              pageTransitionsTheme: const PageTransitionsTheme(builders: {
                TargetPlatform.android: _SilkTransition(),
                TargetPlatform.iOS: _SilkTransition(),
                TargetPlatform.macOS: _SilkTransition(),
              }),
              splashFactory: InkRipple.splashFactory,
              splashColor: palette.accent.withAlpha(26),
              highlightColor: palette.accent.withAlpha(14),
              navigationBarTheme: NavigationBarThemeData(
                  surfaceTintColor: Colors.transparent,
                  elevation: 0,
                  labelTextStyle: WidgetStateProperty.resolveWith((states) =>
                      TextStyle(
                          fontSize: 12,
                          fontWeight: states.contains(WidgetState.selected)
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: states.contains(WidgetState.selected)
                              ? palette.accent
                              : palette.scheme.onSurfaceVariant))),
              cardTheme: palette.light
                  ? CardThemeData(
                      color: palette.surface,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                          side: BorderSide(
                              color: palette.scheme.outlineVariant
                                  .withAlpha(140))))
                  : null,
              inputDecorationTheme: InputDecorationTheme(
                filled: true,
                fillColor: palette.surface,
                prefixIconColor:
                    palette.light ? palette.accent : const Color(0xffb4a6d7),
                hintStyle: TextStyle(
                    color: palette.light
                        ? palette.scheme.onSurfaceVariant
                        : const Color(0xff9997b2)),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: palette.accent),
                ),
              ),
            ),
            home: const Gate(),
          ));
}

class Gate extends ConsumerWidget {
  const Gate({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(startupProvider);
    return Scaffold(
      body: AnimatedSwitcher(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 400),
        child: session.when(
          data: (email) => Login(initialEmail: email),
          error: (error, stack) => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Could not start authentication. Check your setup.'),
                TextButton(
                  onPressed: () => ref.invalidate(startupProvider),
                  child: const Text('Try again'),
                ),
              ],
            ),
          ),
          loading: () => const _LaunchSurface(),
        ),
      ),
    );
  }
}

class _LaunchSurface extends StatelessWidget {
  const _LaunchSurface();
  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark.copyWith(
            systemNavigationBarColor: Colors.white,
            systemNavigationBarIconBrightness: Brightness.dark),
        child: ColoredBox(
          color: Colors.white,
          child: Center(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.0, end: 1.0),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : _launchDuration,
              builder: (_, v, child) => Brand(progress: v),
            ),
          ),
        ),
      );
}

class Brand extends StatelessWidget {
  final double progress;
  const Brand({super.key, this.progress = 1});
  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final accent = primary.computeLuminance() > .18
        ? Color.lerp(primary, const Color(0xff261b46), .63)!
        : primary;
    final p = progress.clamp(0.0, 1.0);
    final reveal =
        const Interval(0, .65, curve: Curves.easeOutCubic).transform(p);
    final ripple =
        const Interval(.1, .94, curve: Curves.easeOutCubic).transform(p);
    final label =
        const Interval(.35, .94, curve: Curves.easeOutCubic).transform(p);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      SizedBox.square(
          dimension: 184,
          child: Stack(alignment: Alignment.center, children: [
            if (ripple < 1)
              Transform.scale(
                  scale: .5 + .49 * ripple,
                  child: DecoratedBox(
                      decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                              color:
                                  accent.withAlpha((80 * (1 - ripple)).round()),
                              width: 1.5)),
                      child: const SizedBox.expand())),
            Transform.translate(
                offset: Offset(0, 10 * (1 - reveal)),
                child: Transform.scale(
                    scale: .78 + .22 * reveal,
                    child: Container(
                        width: 116,
                        height: 116,
                        alignment: Alignment.center,
                        child: ClipOval(
                            child: Image.asset('assets/images/launcher_fox.png',
                                width: 108,
                                height: 108,
                                excludeFromSemantics: true)))))
          ])),
      Opacity(
          opacity: label,
          child: Transform.translate(
              offset: Offset(0, 12 * (1 - label)),
              child: const Text('YumeHub',
                  style: TextStyle(
                      color: const Color(0xff19152b),
                      fontWeight: FontWeight.w800,
                      fontSize: 32,
                      letterSpacing: -1.1)))),
      const SizedBox(height: 6),
      Opacity(
          opacity: const Interval(.58, 1, curve: Curves.easeOut).transform(p),
          child: Text('Watch. Read. Track.',
              style: TextStyle(color: accent, letterSpacing: 1.4)))
    ]);
  }
}

class _SilkTransition extends PageTransitionsBuilder {
  const _SilkTransition();
  @override
  Widget buildTransitions<T>(
      PageRoute<T> route,
      BuildContext context,
      Animation<double> animation,
      Animation<double> secondaryAnimation,
      Widget child) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final ease = animation.drive(CurveTween(curve: Curves.easeOutCubic));
    return ScaleTransition(
        scale: Tween(begin: 1.0, end: .965).animate(
            secondaryAnimation.drive(CurveTween(curve: Curves.easeInOut))),
        child: FadeTransition(
            opacity: ease,
            child: SlideTransition(
                position: Tween<Offset>(
                        begin: const Offset(.065, .018), end: Offset.zero)
                    .animate(ease),
                child: ScaleTransition(
                    scale: Tween(begin: .975, end: 1.0).animate(ease),
                    child: child))));
  }
}
