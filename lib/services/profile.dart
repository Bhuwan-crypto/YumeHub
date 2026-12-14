import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PrivateProfile {
  final String username;
  final String biography;
  final String displayName;
  final String? photo, gender, birthday;
  static const genders = ['Woman', 'Man', 'Non-binary', 'Other'];
  const PrivateProfile(this.username, this.biography,
      {this.displayName = '', this.photo, this.gender, this.birthday});
  bool get empty =>
      username.isEmpty &&
      biography.isEmpty &&
      displayName.isEmpty &&
      gender == null &&
      birthday == null &&
      photo == null;
  String get label => displayName.trim().isNotEmpty
      ? displayName.trim()
      : username.isNotEmpty
          ? username
          : 'My profile';
  Map<String, dynamic> get identity => {
        'display_name': displayName.trim(),
        'gender': gender,
        'birthday': birthday,
        'avatar_jpeg': photo
      };
  static const vault = FlutterSecureStorage();
  Future<void> stage(String host, String uid) async {
    if (!empty)
      await vault.write(
          key: 'profile.draft.$host.$uid',
          value: jsonEncode({...toMap(), ...identity}));
  }

  static String? decodePhoto(String? value) {
    if (value == null || value.length > 131072 || !value.startsWith('/9j/'))
      return null;
    try {
      base64Decode(value);
      return value;
    } on FormatException {
      return null;
    }
  }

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
      data['username'] as String? ?? '', data['biography'] as String? ?? '',
      displayName: data['display_name'] as String? ?? '',
      photo: decodePhoto(data['avatar_jpeg'] as String?),
      gender: data['gender'] as String?,
      birthday: data['birthday'] as String?);
}

class Profiles {
  final SupabaseClient client;
  final String owner;
  Profiles(this.client) : owner = client.auth.currentUser!.id;
  bool supportsIdentity = false;
  String get draftKey =>
      'profile.draft.${Uri.parse(client.rest.url).host}.$owner';
  Future<PrivateProfile?> draft() async {
    checkOwner();
    final data = await PrivateProfile.vault.read(key: draftKey);
    checkOwner();
    return data == null ? null : PrivateProfile.fromMap(jsonDecode(data));
  }

  void checkOwner() {
    if (client.auth.currentUser?.id != owner)
      throw StateError('Account changed');
  }

  Future<PrivateProfile> read() async {
    checkOwner();
    final row = await client
        .from('yume_profiles')
        .select()
        .eq('user_id', owner)
        .single()
        .timeout(const Duration(seconds: 10));
    checkOwner();
    supportsIdentity = row.containsKey('display_name');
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
        .update({...value.toMap(), if (supportsIdentity) ...value.identity})
        .eq('user_id', owner)
        .select()
        .single()
        .timeout(const Duration(seconds: 10));
    checkOwner();
    try {
      if (supportsIdentity) await PrivateProfile.vault.delete(key: draftKey);
    } catch (_) {}
    return PrivateProfile.fromMap(row);
  }
}
