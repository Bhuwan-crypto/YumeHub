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
final startupProvider = FutureProvider((ref) async {
  final results = await Future.wait([
    ref.watch(authProvider).start(),
    Future<String?>.delayed(const Duration(milliseconds: 1350), () => null),
  ]);
  return results.first;
});

class FirstApp extends StatelessWidget {
  const FirstApp({super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<StationTheme>(
      valueListenable: themeChoice,
      builder: (context, palette, _) => MaterialApp(
            title: 'YumeHub',
            debugShowCheckedModeBanner: false,
            theme: ThemeData(
              brightness: Brightness.dark,
              scaffoldBackgroundColor: palette.background,
              colorScheme: ColorScheme.dark(
                primary: palette.accent,
                secondary: palette.accent,
                surface: palette.surface,
                error: pink,
              ),
              inputDecorationTheme: InputDecorationTheme(
                filled: true,
                fillColor: palette.surface,
                prefixIconColor: const Color(0xffb4a6d7),
                hintStyle: const TextStyle(color: Color(0xff9997b2)),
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
        duration: const Duration(milliseconds: 400),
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
          loading: () => Center(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.0, end: 1.0),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (_, v, child) => Opacity(
                opacity: v,
                child: Transform.scale(scale: .7 + .3 * v, child: child),
              ),
              child: const Brand(),
            ),
          ),
        ),
      ),
    );
  }
}

class Brand extends StatelessWidget {
  const Brand({super.key});
  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipOval(child: Image.asset(fox, width: 128, height: 128)),
          const Text(
            'YumeHub',
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 34,
              letterSpacing: -1,
            ),
          ),
          const Text(
            'Watch. Read. Track.',
            style: TextStyle(color: Color(0xffcbb9ff), letterSpacing: 1.4),
          ),
        ],
      );
}
