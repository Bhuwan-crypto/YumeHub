import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/profile.dart';
import 'identity_fields.dart';

class ProfileEditor extends StatefulWidget {
  final Profiles store;
  const ProfileEditor(this.store, {super.key});
  @override
  State<ProfileEditor> createState() => _ProfileEditorState();
}

class _ProfileEditorState extends State<ProfileEditor> {
  final name = TextEditingController(), bio = TextEditingController();
  final identity = GlobalKey<IdentityState>();
  PrivateProfile? initial;
  final key = GlobalKey<FormState>();
  bool loaded = false, busy = false;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    name.dispose();
    bio.dispose();
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final profile = await widget.store.read();
      if (!mounted) return;
      initial = profile;
      if (profile.empty && widget.store.supportsIdentity) {
        try {
          initial = await widget.store.draft() ?? profile;
        } catch (_) {}
        if (!mounted) return;
      }
      name.text = initial!.username;
      bio.text = profile.biography;
      loaded = true;
    } catch (_) {
      error =
          'Could not load your profile. Your device library is still available.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> save() async {
    if (busy || !key.currentState!.validate()) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final saved = await widget.store.save(
          identity.currentState?.profile(name.text, bio.text) ??
              PrivateProfile(name.text, bio.text));
      if (mounted) Navigator.pop(context, saved);
    } catch (e) {
      if (mounted)
        setState(() {
          busy = false;
          error = e is PostgrestException && e.code == '23505'
              ? 'That username is taken.'
              : 'Could not save. Check your connection and retry.';
        });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Private profile')),
        body: SafeArea(
            child: Center(
                child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 580),
          child: Form(
              key: key,
              child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                            'Only you can view this profile. Changes are saved to your account.'),
                        const SizedBox(height: 20),
                        if (loaded) ...[
                          if (widget.store.supportsIdentity)
                            IdentityFields(
                                key: identity,
                                initial: initial!,
                                enabled: !busy)
                          else
                            const Text(
                                'Extra profile fields need the latest server update.'),
                          TextFormField(
                              controller: name,
                              enabled: !busy,
                              validator: PrivateProfile.validateName,
                              maxLength: 30,
                              decoration: const InputDecoration(
                                  labelText: 'Username',
                                  helperText:
                                      'Optional • lowercase letters, digits and _')),
                          const SizedBox(height: 16),
                          TextFormField(
                              controller: bio,
                              enabled: !busy,
                              minLines: 3,
                              maxLines: 6,
                              maxLength: 500,
                              decoration: const InputDecoration(
                                  labelText: 'Biography')),
                        ],
                        if (error != null)
                          Padding(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              child: Text(error!,
                                  style: TextStyle(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .error))),
                        if (busy)
                          const LinearProgressIndicator()
                        else
                          FilledButton(
                              onPressed: loaded ? save : load,
                              child: Text(loaded ? 'Save profile' : 'Retry')),
                      ]))),
        ))),
      );
}
