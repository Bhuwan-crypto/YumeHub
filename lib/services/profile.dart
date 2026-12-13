import 'package:supabase_flutter/supabase_flutter.dart';

class PrivateProfile {
  final String username;
  final String biography;
  const PrivateProfile(this.username, this.biography);

  static String? validateName(String? input) {
    final name = input?.trim().toLowerCase() ?? '';
    if (name.isEmpty || RegExp(r'^[a-z0-9_]{3,30}$').hasMatch(name))
      return null;
    return 'Use 3–30 letters, numbers or underscores.';
  }

  Map<String, dynamic> toMap() => {
        'username':
            username.trim().isEmpty ? null : username.trim().toLowerCase(),
        'biography': biography.trim(),
      };
  factory PrivateProfile.fromMap(Map<String, dynamic> data) => PrivateProfile(
      data['username'] as String? ?? '', data['biography'] as String? ?? '');
}

class Profiles {
  final SupabaseClient client;
  final String owner;
  Profiles(this.client) : owner = client.auth.currentUser!.id;
  void checkOwner() {
    if (client.auth.currentUser?.id != owner)
      throw StateError('Account changed');
  }

  Future<PrivateProfile> read() async {
    checkOwner();
    final row = await client
        .from('yume_profiles')
        .select('username,biography')
        .eq('user_id', owner)
        .single()
        .timeout(const Duration(seconds: 10));
    checkOwner();
    return PrivateProfile.fromMap(row);
  }

  Future<PrivateProfile> save(PrivateProfile value) async {
    checkOwner();
    if (PrivateProfile.validateName(value.username) != null ||
        value.biography.runes.length > 500) {
      throw const FormatException('Check username or biography.');
    }
    final row = await client
        .from('yume_profiles')
        .update(value.toMap())
        .eq('user_id', owner)
        .select('username,biography')
        .single()
        .timeout(const Duration(seconds: 10));
    checkOwner();
    return PrivateProfile.fromMap(row);
  }
}
