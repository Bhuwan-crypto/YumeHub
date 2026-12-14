import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SessionVault extends LocalStorage {
  final String key;
  const SessionVault(this.key);
  static const storage = FlutterSecureStorage();
  @override
  Future<void> initialize() async {}
  @override
  Future<String?> accessToken() => storage.read(key: key);
  @override
  Future<bool> hasAccessToken() async => await accessToken() != null;
  @override
  Future<void> persistSession(String persistSessionString) =>
      storage.write(key: key, value: persistSessionString);
  @override
  Future<void> removePersistedSession() => storage.delete(key: key);
}

class ProofVault extends GotrueAsyncStorage {
  final String host;
  const ProofVault(this.host);
  String _name(String key) => 'yumehub.pkce.$host.$key';
  @override
  Future<String?> getItem({required String key}) =>
      SessionVault.storage.read(key: _name(key));
  @override
  Future<void> setItem({required String key, required String value}) =>
      SessionVault.storage.write(key: _name(key), value: value);
  @override
  Future<void> removeItem({required String key}) =>
      SessionVault.storage.delete(key: _name(key));
}

class CloudAuth {
  String? signupId;
  static const useCodes = bool.fromEnvironment('SUPABASE_EMAIL_CODES');
  static const callback = 'yumehub://auth/callback';
  static const String? redirect = useCodes ? null : callback;

  static bool accepts(Uri uri) =>
      uri.scheme == 'yumehub' &&
      uri.host == 'auth' &&
      uri.path == '/callback' &&
      !uri.hasPort &&
      uri.userInfo.isEmpty &&
      !uri.hasFragment;

  Future<void> requestReset(String email) =>
      auth.resetPasswordForEmail(email, redirectTo: redirect);

  // Exchange in memory so a recovery link never unlocks the library.
  Future<String> finishLink(
      Uri uri, Future<String?> Function() askPassword) async {
    final codes = uri.queryParametersAll['code'];
    if (!accepts(uri) ||
        codes == null ||
        codes.length != 1 ||
        codes.single.isEmpty ||
        uri.queryParameters.containsKey('error')) {
      throw const FormatException(
          'Invalid or expired link. Request a new email.');
    }
    final temporary = createRecoveryClient();
    try {
      final result = await temporary.auth.exchangeCodeForSession(codes.single);
      if (result.redirectType != AuthChangeEvent.passwordRecovery.name) {
        return 'Email verified. Sign in to continue.';
      }
      final password = await askPassword();
      if (password == null)
        return 'Reset canceled. Request a new link to try again.';
      await temporary.auth.updateUser(UserAttributes(password: password));
      return 'Password updated. Sign in with your new password.';
    } finally {
      await temporary.dispose();
    }
  }

  static const url = String.fromEnvironment('SUPABASE_URL');
  static const key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  static const configured = url != '' || key != '';
  static bool valid(String endpoint, String token) {
    final uri = Uri.tryParse(endpoint);
    return uri != null &&
        uri.scheme == 'https' &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty &&
        !uri.hasQuery &&
        !uri.hasFragment &&
        (uri.path.isEmpty || uri.path == '/') &&
        token.startsWith('sb_publishable_') &&
        token.length > 15;
  }

  GoTrueClient get auth => Supabase.instance.client.auth;
  Stream<void> get signOutEvents => auth.onAuthStateChange
      .where((state) => state.event == AuthChangeEvent.signedOut)
      .map((_) {});
  String get host => Uri.parse(url).host;
  String get owner => 'supabase.$host.${auth.currentUser!.id}';

  Future<String?> start() async {
    if (!valid(url, key)) throw StateError('Invalid Supabase client settings');
    await Supabase.initialize(
        url: url,
        publishableKey: key,
        debug: false,
        authOptions: FlutterAuthClientOptions(
            detectSessionInUri: false,
            authFlowType: AuthFlowType.pkce,
            pkceAsyncStorage: ProofVault(host),
            localStorage: SessionVault('yumehub.session.$host')));
    return auth.currentSession?.user.email;
  }

  Future<String?> submit(String email, String password, bool signup) async {
    final response = signup
        ? await auth.signUp(
            email: email, password: password, emailRedirectTo: redirect)
        : await auth.signInWithPassword(email: email, password: password);
    signupId = signup ? response.user?.id : null;
    return response.session?.user.email;
  }

  Future<String> verify(String email, String code) async {
    final response =
        await auth.verifyOTP(email: email, token: code, type: OtpType.email);
    return response.session!.user.email!;
  }

  Future<String> google(String token) async {
    final response = await auth.signInWithIdToken(
        provider: OAuthProvider.google, idToken: token);
    return response.session!.user.email!;
  }

  SupabaseClient createRecoveryClient() => SupabaseClient(url, key,
      authOptions: AuthClientOptions(
          authFlowType: AuthFlowType.pkce,
          pkceAsyncStorage: ProofVault(host),
          autoRefreshToken: false));

  // Recovery must never replace the persisted tracking session.
  Future<void> changePassword(
      String email, String code, String password) async {
    final temporary = createRecoveryClient();
    try {
      await temporary.auth
          .verifyOTP(email: email, token: code, type: OtpType.recovery);
      await temporary.auth.updateUser(UserAttributes(password: password));
    } finally {
      await temporary.dispose();
    }
  }

  Future<void> logout() async {
    await auth.signOut(scope: SignOutScope.local);
    await SessionVault('yumehub.session.$host').removePersistedSession();
  }
}
