import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../main.dart';
import '../services/auth.dart';

Uri? publicDestination(String value) {
  final uri = Uri.tryParse(value);
  if (uri == null || uri.userInfo.isNotEmpty) return null;
  if (uri.scheme == 'https' && uri.host.isNotEmpty) return uri;
  if (uri.scheme == 'mailto' &&
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(uri.path)) return uri;
  return null;
}

class AboutTile extends StatelessWidget {
  const AboutTile({super.key});
  @override
  Widget build(BuildContext context) => ListTile(
        leading: const Icon(Icons.info_outline),
        title: const Text('About Developer'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => const AboutScreen())),
      );
}

class SettingsScreen extends StatelessWidget {
  final bool guest;
  const SettingsScreen({super.key, this.guest = false});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Settings')),
        body: SafeArea(
            child: Center(
                child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: ListView(padding: const EdgeInsets.all(16), children: [
            ListTile(
                leading: const Icon(Icons.account_circle_outlined),
                title: const Text('Account'),
                subtitle: Text(guest
                    ? 'Guest'
                    : AuthStore.isDemo
                        ? 'Local demo'
                        : AuthStore.useSupabase
                            ? 'Supabase'
                            : 'Firebase')),
            ListTile(
                leading: const Icon(Icons.phone_android),
                title: const Text('Library storage'),
                subtitle: Text(!guest && AuthStore.useSupabase
                    ? 'Device storage with manual cloud sync in Profile.'
                    : 'On this device only. Changing accounts switches libraries.')),
            const Divider(),
            const AboutTile(),
            ListTile(
                leading: const Icon(Icons.description_outlined),
                title: const Text('Open-source licenses'),
                onTap: () => showLicensePage(
                    context: context, applicationName: 'YumeHub')),
          ]),
        ))),
      );
}

class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});
  @override
  State<AboutScreen> createState() => _AboutState();
}

class _AboutState extends State<AboutScreen> {
  late final info = PackageInfo.fromPlatform();
  static const accent = Color(0xffcbb9ff);

  Widget link(IconData icon, String label, String value) {
    if (value.isEmpty &&
        (label == 'Privacy policy' || label == 'Terms of service')) {
      return ExpansionTile(
          leading: Icon(icon),
          title: Text(label),
          subtitle: const Text('Draft for review'),
          children: [
            Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                child: Text(label == 'Privacy policy'
                    ? 'Your titles, progress, ratings and favorites stay in app preferences on this device. In Supabase mode, choosing cloud sync also stores the library, notes and history in your private cloud account. Signing out keeps local copies here. Clearing app data can erase them. Demo accounts use local password verifiers. Cloud builds send sign-in details to the configured authentication provider. Searches and cover requests go to catalog and image providers. Sending feedback opens your email app. Only send information you want the developer to receive. For privacy requests, contact apexbhuwan@gmail.com.'
                    : 'This development build is for personal tracking. Use test credentials in demo mode. Respect catalog providers and the rights of creators. Catalog results may change or become unavailable. Keep a separate record of important progress before removing the app. For help, contact apexbhuwan@gmail.com.'))
          ]);
    }
    final uri = publicDestination(value);
    return ListTile(
      leading: Icon(icon),
      title: Text(label),
      enabled: uri != null,
      subtitle: uri == null ? const Text('Not configured') : null,
      trailing: uri == null ? null : const Icon(Icons.open_in_new, size: 18),
      onTap: uri == null
          ? null
          : () async {
              try {
                if (await launchUrl(uri, mode: LaunchMode.externalApplication))
                  return;
              } catch (_) {
                // Missing browser or email client.
              }
              if (mounted)
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Could not open this link.')));
            },
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('About Developer')),
        body: SafeArea(
            child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          child: Center(
              child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(children: [
              const Brand(),
              const SizedBox(height: 8),
              FutureBuilder<PackageInfo>(
                  future: info,
                  builder: (_, result) {
                    final data = result.data;
                    return Text(
                        data == null
                            ? (result.hasError
                                ? 'Version unavailable'
                                : 'Loading version…')
                            : 'Version ${data.version} (${data.buildNumber})',
                        style: const TextStyle(color: accent));
                  }),
              const Divider(height: 40),
              const Text('CREATED & DEVELOPED BY',
                  textAlign: TextAlign.center,
                  style:
                      TextStyle(color: cyan, letterSpacing: 1.5, fontSize: 12)),
              const SizedBox(height: 6),
              const Text('Bhuwan Bhatt',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 23)),
              const Text('Founder & Developer',
                  style: TextStyle(color: accent)),
              const SizedBox(height: 20),
              Card(
                  color: panel,
                  child: Column(children: [
                    link(
                        Icons.mail_outline,
                        'Contact developer',
                        const String.fromEnvironment('CONTACT_URI',
                            defaultValue: 'mailto:apexbhuwan@gmail.com')),
                    link(
                        Icons.code,
                        'GitHub',
                        const String.fromEnvironment('GITHUB_URL',
                            defaultValue: 'https://github.com/Bhuwan-crypto')),
                    link(
                        Icons.chat_bubble_outline,
                        'Send feedback',
                        const String.fromEnvironment('FEEDBACK_URI',
                            defaultValue:
                                'mailto:apexbhuwan@gmail.com?subject=YumeHub%20feedback')),
                    link(
                        Icons.bug_report_outlined,
                        'Report a bug',
                        const String.fromEnvironment('BUG_URI',
                            defaultValue:
                                'mailto:apexbhuwan@gmail.com?subject=YumeHub%20bug%20report')),
                  ])),
              Card(
                  color: panel,
                  child: Column(children: [
                    const ExpansionTile(
                        leading: Icon(Icons.auto_awesome_outlined),
                        title: Text("What's new"),
                        children: [
                          ListTile(
                              title: Text(
                                  'Find account and storage information in Settings. Open About from Profile or Settings to check your installed version and licenses.')),
                        ]),
                    const ExpansionTile(
                        leading: Icon(Icons.history),
                        title: Text('Changelog'),
                        children: [
                          ListTile(
                              title: Text('Development build'),
                              subtitle: Text(
                                  'Updated branding, About and Settings. Optional Supabase sign-in.')),
                          ListTile(
                              title: Text('1.0.0+1'),
                              subtitle: Text(
                                  'Discovery and on-device tracking across seven formats, favorites, ratings and profile statistics.')),
                        ]),
                    link(Icons.privacy_tip_outlined, 'Privacy policy',
                        const String.fromEnvironment('PRIVACY_URL')),
                    link(Icons.gavel, 'Terms of service',
                        const String.fromEnvironment('TERMS_URL')),
                    ListTile(
                        leading: const Icon(Icons.description_outlined),
                        title: const Text('Open-source licenses'),
                        onTap: () => showLicensePage(
                            context: context, applicationName: 'YumeHub')),
                  ])),
              const SizedBox(height: 28),
              const Text('© 2026 YumeHub'),
              const Text('All tracking in one place',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.bold, color: accent)),
            ]),
          )),
        )),
      );
}
