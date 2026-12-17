import 'dart:convert';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform, kIsWeb;
import 'package:flutter/services.dart' show MethodChannel;
import 'package:material_ui/material_ui.dart';
import '../services/profile.dart';

class ProfileAvatar extends StatefulWidget {
  final String? photo;
  final double radius;
  const ProfileAvatar(this.photo, {super.key, this.radius = 25});
  @override
  State<ProfileAvatar> createState() => _ProfileAvatarState();
}

class _ProfileAvatarState extends State<ProfileAvatar> {
  // Reuse the same MemoryImage key across keyboard and theme rebuilds.
  MemoryImage? image;
  void decode() {
    final photo = widget.photo;
    try {
      image = photo == null ? null : MemoryImage(base64Decode(photo));
    } on FormatException {
      image = null;
    }
  }

  @override
  void initState() {
    super.initState();
    decode();
  }

  @override
  void didUpdateWidget(ProfileAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photo != widget.photo) decode();
  }

  @override
  Widget build(BuildContext context) {
    final radius = widget.radius;
    final fallback = Icon(Icons.person_outline_rounded,
        size: radius * 1.25, color: const Color(0xffe0caff));
    return CircleAvatar(
        radius: radius,
        backgroundColor: const Color(0xff382858),
        child: image == null
            ? fallback
            : ClipOval(
                child: Image(
                    image: ResizeImage.resizeIfNeeded(
                        (radius * 2 * MediaQuery.devicePixelRatioOf(context))
                            .ceil(),
                        null,
                        image!),
                    width: radius * 2,
                    height: radius * 2,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => fallback)));
  }
}

class IdentityFields extends StatefulWidget {
  final PrivateProfile initial;
  final bool enabled;
  const IdentityFields(
      {super.key,
      this.initial = const PrivateProfile('', ''),
      this.enabled = true});
  @override
  State<IdentityFields> createState() => IdentityState();
}

class IdentityState extends State<IdentityFields> {
  late final display = TextEditingController(text: widget.initial.displayName);
  late String? gender = widget.initial.gender,
      birthday = widget.initial.birthday,
      photo = widget.initial.photo;
  bool picking = false;
  PrivateProfile profile(String username, String bio) =>
      PrivateProfile(username, bio,
          displayName: display.text.trim(),
          gender: gender,
          birthday: birthday,
          photo: photo);
  @override
  void dispose() {
    display.dispose();
    super.dispose();
  }

  Future<void> pick() async {
    if (picking) return;
    setState(() => picking = true);
    try {
      final image = await const MethodChannel('yumehub/library')
          .invokeMethod<String>('photo');
      if (mounted && image != null) setState(() => photo = image);
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Could not open photo. Try a different image.')));
    } finally {
      if (mounted) setState(() => picking = false);
    }
  }

  Future<void> date() async {
    final now = DateTime.now();
    final value = await showDatePicker(
        context: context,
        firstDate: DateTime(1900),
        lastDate: now,
        initialDate: birthday == null ? null : DateTime.tryParse(birthday!),
        initialDatePickerMode: DatePickerMode.year);
    if (mounted && value != null)
      setState(() => birthday = value.toIso8601String().substring(0, 10));
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.enabled && !picking;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) ...[
        ListTile(
            contentPadding: EdgeInsets.zero,
            leading: ProfileAvatar(photo),
            title: Text(photo == null ? 'Add profile photo' : 'Change photo'),
            subtitle: const Text('Optional'),
            onTap: enabled ? pick : null,
            trailing: photo == null
                ? null
                : IconButton(
                    tooltip: 'Remove photo',
                    onPressed:
                        enabled ? () => setState(() => photo = null) : null,
                    icon: const Icon(Icons.close))),
        const SizedBox(height: 12)
      ],
      TextFormField(
          controller: display,
          enabled: enabled,
          maxLength: 40,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
              labelText: 'Display name',
              prefixIcon: Icon(Icons.person_outline)),
          validator: (s) =>
              s!.trim().runes.length > 40 ? 'Use up to 40 characters.' : null),
      const SizedBox(height: 8),
      DropdownButtonFormField<String>(
          initialValue: gender,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Gender (optional)'),
          items: [
            const DropdownMenuItem<String>(
                value: null, child: Text('Prefer not to say')),
            for (final item in PrivateProfile.genders)
              DropdownMenuItem(value: item, child: Text(item))
          ],
          onChanged: enabled ? (v) => setState(() => gender = v) : null),
      const SizedBox(height: 12),
      ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.calendar_month_outlined),
          title: Text(birthday ?? 'Birthday (optional)'),
          onTap: enabled ? date : null,
          trailing: birthday == null
              ? null
              : IconButton(
                  tooltip: 'Clear birthday',
                  onPressed:
                      enabled ? () => setState(() => birthday = null) : null,
                  icon: const Icon(Icons.close))),
      const SizedBox(height: 12)
    ]);
  }
}
