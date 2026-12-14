import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/services.dart' show MethodChannel;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/xml_import.dart';
import 'railway.dart';

class BannerPicture extends StatefulWidget {
  final String owner;
  const BannerPicture(this.owner, {super.key});
  @override
  State<BannerPicture> createState() => BannerPictureState();
}

class BannerPictureState extends State<BannerPicture> {
  Uint8List? photo;
  bool busy = false;
  String get keyName => 'profile.banner.v1.${widget.owner}';
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final encoded =
          (await SharedPreferences.getInstance()).getString(keyName);
      if (mounted && !busy && encoded != null) {
        final bytes = base64Decode(encoded);
        setState(() => photo = bytes);
      }
    } catch (_) {}
  }

  Future<void> choose() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final action = await showModalBottomSheet<String>(
          context: context,
          builder: (context) => SafeArea(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                ListTile(
                    leading: const Icon(Icons.photo_library_outlined),
                    title: const Text('Choose from gallery'),
                    subtitle:
                        const Text('Saved to this profile on this device'),
                    onTap: () => Navigator.pop(context, 'pick')),
                if (photo != null)
                  ListTile(
                      leading: const Icon(Icons.restore),
                      title: const Text('Restore railway banner'),
                      onTap: () => Navigator.pop(context, 'reset'))
              ])));
      if (action == null || !mounted) return;
      String? encoded;
      Uint8List? next;
      if (action == 'pick') {
        encoded = await const MethodChannel('yumehub/library')
            .invokeMethod<String>('banner');
        if (encoded == null || !mounted) return;
        next = base64Decode(encoded);
        final image = next;
        final approved = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
                    title: const Text('Profile banner'),
                    content: AspectRatio(
                        aspectRatio: 1.65,
                        child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.memory(image, fit: BoxFit.cover))),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Cancel')),
                      FilledButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text('Use banner'))
                    ]));
        if (approved != true || !mounted) return;
      }
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      final ok = encoded == null
          ? await prefs.remove(keyName)
          : await prefs.setString(keyName, encoded);
      if (!ok) throw StateError('storage');
      if (mounted) setState(() => photo = next);
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Could not use this photo. Try a different image.')));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        if (photo == null)
          const Landscape(station: true)
        else
          Image.memory(photo!,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const Landscape(station: true)),
        IgnorePointer(
            child: DecoratedBox(
                decoration: BoxDecoration(
                    gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
              const Color(0x99000000),
              Colors.transparent,
              const Color(0x55000000),
              Theme.of(context).scaffoldBackgroundColor
            ],
                        stops: const [
              0,
              .32,
              .65,
              1
            ])))),
      ]);
}

class ImportPreview extends StatelessWidget {
  final LibraryImport plan;
  final String profile;
  const ImportPreview(this.plan, this.profile, {super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Review import')),
      bottomNavigationBar: SafeArea(
          child: Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton(
                  onPressed: plan.additions.isEmpty
                      ? null
                      : () => Navigator.pop(context, true),
                  child: Text('Add ${plan.additions.length} to My List')))),
      body: SafeArea(
          child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: plan.additions.length + 1,
              itemBuilder: (context, i) {
                if (i == 0)
                  return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(profile,
                            style: Theme.of(context).textTheme.titleLarge),
                        const SizedBox(height: 12),
                        Text(
                            '${plan.additions.length} new · ${plan.duplicates} duplicates · ${plan.invalid} unsupported'),
                        const SizedBox(height: 12),
                        const Text(
                            'Only new titles will be added on this device. Existing entries stay unchanged. Use Cloud sync separately to upload your library, including imported notes.'),
                        const Divider(height: 28)
                      ]);
                final e = plan.additions[i - 1];
                return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(e.title.name),
                    subtitle: Text(
                        '${e.title.kind} · ${e.status} · ${e.title.progressText(e.progress)}'),
                    trailing: e.score == 0 ? null : Text('★ ${e.score}'));
              })));
}
