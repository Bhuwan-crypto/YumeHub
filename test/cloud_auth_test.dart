import 'dart:convert';
import 'package:first_app/services/cloud_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const address = 'reader@example.org';
const user = {
  'id': 'test-id',
  'email': address,
  'aud': 'authenticated',
  'created_at': '2026-01-01T00:00:00Z'
};

class MemoryProof extends GotrueAsyncStorage {
  String? proof;
  @override
  Future<void> setItem({required String key, required String value}) async {
    proof = value;
  }

  @override
  Future<String?> getItem({required String key}) async => proof;
  @override
  Future<void> removeItem({required String key}) async {
    proof = null;
  }
}

class TestCloud extends CloudAuth {
  final storage = MemoryProof();
  final requests = <http.Request>[];
  late final transport = MockClient((request) async {
    requests.add(request);
    final body = jsonDecode(request.body);
    if (request.url.path.endsWith('/token')) {
      return http.Response(
          jsonEncode({
            'user': user,
            'access_token': 'test-token',
            'token_type': 'bearer',
            'refresh_token': 'test-refresh',
            'expires_in': 3600
          }),
          200);
    }
    if (request.url.path.endsWith('/verify')) {
      if (body['token'] != '123456') {
        return http.Response(
            jsonEncode({'msg': 'Expired', 'error_code': 'otp_expired'}), 403);
      }
      return http.Response(
          jsonEncode({
            'user': user,
            'access_token': 'test-token',
            'token_type': 'bearer',
            'refresh_token': 'test-refresh',
            'expires_in': 3600
          }),
          200);
    }
    return http.Response(jsonEncode(user), 200);
  });

  @override
  late final auth = GoTrueClient(
      url: 'https://example.org/auth/v1',
      httpClient: transport,
      autoRefreshToken: false,
      asyncStorage: storage,
      flowType: AuthFlowType.pkce);
  @override
  SupabaseClient createRecoveryClient() =>
      SupabaseClient('https://example.org', 'test',
          httpClient: transport,
          authOptions: AuthClientOptions(
              authFlowType: AuthFlowType.pkce,
              pkceAsyncStorage: storage,
              autoRefreshToken: false));
}

void main() {
  late TestCloud cloud;
  setUp(() => cloud = TestCloud());
  tearDown(() => cloud.auth.dispose());

  for (final recovery in [true, false]) {
    test('Email link exchanges PKCE proof in isolation, recovery=$recovery',
        () async {
      if (recovery) {
        await cloud.requestReset(address);
      } else {
        await cloud.submit(address, 'test-password', true);
      }
      final request = cloud.requests.first;
      expect(request.url.queryParameters['redirect_to'], CloudAuth.callback);
      expect(jsonDecode(request.body)['code_challenge_method'], 's256');
      final verifier = cloud.storage.proof!.split('/').first;
      var asked = false;
      final message = await cloud
          .finishLink(Uri.parse('yumehub://auth/callback?code=abc'), () async {
        asked = true;
        return 'new-password';
      });
      expect(message, contains('Sign in'));
      expect(asked, recovery);
      expect(cloud.requests.length, recovery ? 3 : 2);
      expect(jsonDecode(cloud.requests[1].body)['code_verifier'], verifier);
      expect(cloud.auth.currentSession, isNull);
      expect(cloud.storage.proof, isNull);
    });
  }

  test('Unrelated or malformed callbacks never start a session', () async {
    for (final value in [
      'https://auth/callback?code=x',
      'yumehub://other/callback?code=x',
      'yumehub://auth/callback?code=x&code=y',
      'yumehub://auth/callback#error=expired'
    ]) {
      await expectLater(cloud.finishLink(Uri.parse(value), () async => null),
          throwsFormatException);
    }
    expect(cloud.requests, isEmpty);
  });

  test('Signup waits for confirmation before returning a session', () async {
    expect(await cloud.submit(address, 'test-password', true), isNull);
    expect(cloud.auth.currentSession, isNull);
    expect(await cloud.verify(address, '123456'), address);
    expect(jsonDecode(cloud.requests.last.body)['type'], 'email');
    expect(cloud.auth.currentUser?.email, address);
  });

  test('Recovery verifies the code before changing a password in isolation',
      () async {
    await cloud.auth.resetPasswordForEmail(address);
    await cloud.changePassword(address, '123456', 'new-password');
    expect(cloud.requests.map((r) => r.url.path.split('/').last),
        ['recover', 'verify', 'user']);
    expect(jsonDecode(cloud.requests[1].body)['type'], 'recovery');
    expect(jsonDecode(cloud.requests.last.body)['password'], 'new-password');
    expect(cloud.auth.currentSession, isNull);
  });

  test('Rejected recovery code cannot trigger a password update', () async {
    await expectLater(cloud.changePassword(address, '999999', 'new-password'),
        throwsA(isA<AuthException>()));
    expect(cloud.requests.single.url.path, endsWith('/verify'));
    expect(cloud.auth.currentSession, isNull);
  });
}
