import 'themes.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'identity_fields.dart';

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

class SettingsScreen extends StatefulWidget {
  final bool guest;
  final bool Function()? canExport;
  final ({String name, String handle, String? photo}) Function()? identity;
  final Future<void> Function()? edit, sync, readList, writeList, removeList;
  const SettingsScreen(
      {super.key,
      this.guest = false,
      this.identity,
      this.edit,
      this.sync,
      this.readList,
      this.canExport,
      this.removeList,
      this.writeList});
  @override
  State<SettingsScreen> createState() => _SettingsState();
}

Widget _heading(String title) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 10),
    child: Text(title,
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)));

class _SettingsState extends State<SettingsScreen> {
  Future<void> runAction(Future<void> Function() fn) async {
    await fn();
    if (mounted) setState(() {});
  }

  Future<void> edit() async {
    await widget.edit?.call();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.identity?.call();
    const arrow = Icon(Icons.chevron_right);
    return Scaffold(
        appBar: AppBar(title: const Text('Settings')),
        body: SafeArea(
            child: Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 600),
                    child:
                        ListView(padding: const EdgeInsets.all(14), children: [
                      _heading('Account'),
                      Card(
                          child: ListTile(
                              leading: ProfileAvatar(user?.photo),
                              title: Text(
                                  user?.name ??
                                      (widget.guest ? 'Guest' : 'My profile'),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 18)),
                              subtitle: Text(user?.handle ?? 'On this device'),
                              onTap: widget.edit == null ? null : edit,
                              trailing: widget.edit == null ? null : arrow)),
                      Card(
                          child: Column(children: [
                        ListTile(
                            leading: const Icon(Icons.cloud_outlined),
                            title: const Text('Cloud sync'),
                            subtitle: Text(widget.sync == null
                                ? 'On this device only'
                                : 'Review and sync changes'),
                            onTap: widget.sync == null
                                ? null
                                : () => runAction(widget.sync!),
                            trailing: widget.sync == null ? null : arrow)
                      ])),
                      _heading('Appearance'),
                      Card(
                          child: ListTile(
                              leading: const Icon(Icons.palette_outlined),
                              title: const Text('Themes'),
                              trailing: ValueListenableBuilder<StationTheme>(
                                  valueListenable: themeChoice,
                                  builder: (_, t, __) => Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [ThemeDots(t), arrow])),
                              onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                      builder: (_) => const ThemeChooser())))),
                      if (widget.readList != null) ...[
                        _heading('Library'),
                        Card(
                            child: Column(children: [
                          ListTile(
                              leading: const Icon(Icons.upload_file_outlined),
                              title: const Text('Import library'),
                              subtitle: const Text(
                                  'Choose XML or JSON · Review before importing'),
                              onTap: () => runAction(widget.readList!),
                              trailing: arrow),
                          ListTile(
                              leading: const Icon(Icons.download_outlined),
                              title: const Text('Export library'),
                              onTap: widget.canExport?.call() == false
                                  ? null
                                  : widget.writeList,
                              trailing: arrow),
                          if (widget.removeList != null)
                            ListTile(
                                leading:
                                    const Icon(Icons.delete_outline_rounded),
                                title: const Text('Remove from My List'),
                                subtitle: const Text(
                                    'Choose formats and review titles'),
                                onTap: widget.canExport?.call() == false
                                    ? null
                                    : () => runAction(widget.removeList!),
                                trailing: arrow)
                        ]))
                      ],
                      _heading('About Developer'),
                      const Card(child: AboutTile())
                    ])))));
  }
}

class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});
  @override
  State<AboutScreen> createState() => _AboutState();
}

class _AboutState extends State<AboutScreen> {
  late final info = PackageInfo.fromPlatform();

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
                    ? 'Your titles, progress, ratings and favorites stay in app preferences on this device. In Supabase mode, choosing cloud sync also stores the library, notes and history in your private cloud account. Signing out keeps local copies here. Clearing app data can erase them. Demo accounts use local password verifiers. Cloud builds send sign-in details to the configured authentication provider. Searches and cover requests go to catalog and image providers. Online YumeAI messages and up to five recent exchanges go through Supabase to Google. Enabling Share My List also shares up to 40 titles with progress, ratings, status and favorites. Sending feedback opens your email app. Only send information you want the developer to receive. For privacy requests, contact apexbhuwan@gmail.com.'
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

  Widget contact(IconData icon, String label, String value) => Expanded(
      child: OutlinedButton.icon(
          onPressed: () async {
            final uri = publicDestination(value);
            try {
              if (uri != null &&
                  await launchUrl(uri, mode: LaunchMode.externalApplication))
                return;
            } catch (_) {}
            if (mounted)
              ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Could not open this link.')));
          },
          icon: Icon(icon),
          label: Text(label)));
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('About Developer')),
      body: SafeArea(
          child: Center(
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
                      children: [
                        Stack(alignment: Alignment.bottomCenter, children: [
                          Padding(
                              padding: const EdgeInsets.only(bottom: 38),
                              child: AspectRatio(
                                  aspectRatio: 2.15,
                                  child: ClipRRect(
                                      borderRadius: BorderRadius.circular(18),
                                      child: const Scenery()))),
                          Image.asset("assets/images/kitsune.png", width: 94)
                        ]),
                        const Text('Bhuwan',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 26)),
                        const Text('Creator of YumeHub',
                            textAlign: TextAlign.center),
                        const Padding(
                            padding: EdgeInsets.symmetric(
                                horizontal: 18, vertical: 18),
                            child: Text(
                                'I built YumeHub to keep my favourite stories in one place.',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 16))),
                        Row(children: [
                          contact(
                              Icons.code,
                              'GitHub',
                              const String.fromEnvironment('GITHUB_URL',
                                  defaultValue:
                                      'https://github.com/Bhuwan-crypto')),
                          const SizedBox(width: 10),
                          contact(
                              Icons.mail_outline,
                              'Email',
                              const String.fromEnvironment('CONTACT_URI',
                                  defaultValue: 'mailto:apexbhuwan@gmail.com'))
                        ]),
                        const SizedBox(height: 12),
                        Card(
                            child: Column(children: [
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
                          link(Icons.privacy_tip_outlined, 'Privacy policy',
                              const String.fromEnvironment('PRIVACY_URL')),
                          link(Icons.gavel, 'Terms of service',
                              const String.fromEnvironment('TERMS_URL')),
                        ])),
                        const SizedBox(height: 16),
                        FutureBuilder<PackageInfo>(
                            future: info,
                            builder: (_, r) => Text(
                                'Bhuwan Bhatt · Founder & Developer${r.hasData ? " · v${r.data!.version}" : ""}',
                                textAlign: TextAlign.center)),
                        Text('All tracking in one place',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.primary,
                                fontWeight: FontWeight.bold))
                      ])))));
}
