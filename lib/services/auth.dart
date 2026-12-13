import 'dart:convert';
import 'dart:math';
import 'cloud_auth.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import 'package:cryptography/cryptography.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Only the offline practice mode uses a local verifier. Firebase manages its
// own credentials and sessions. Never save a password in preferences.
Future<String> _derive(List<String> input) async {
  final key = await Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: 120000,
    bits: 256,
  ).deriveKey(
    secretKey: SecretKey(utf8.encode(input.first)),
    nonce: utf8.encode(input.last),
  );
  return base64Encode(await key.extractBytes());
}

class AuthStore {
  static const project = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const client = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');
  static const sample = 'hello@example.com';
  static const session = 'demo.session';
  static const useSupabase = CloudAuth.configured;
  static const isDemo = project == '' && !useSupabase;
  final cloud = CloudAuth();
  String owner(String email) => isDemo
      ? 'demo.$email'
      : useSupabase
          ? cloud.owner
          : 'firebase.${firebase.currentUser!.uid}';
  late final SharedPreferences prefs;
  FirebaseAuth get firebase => FirebaseAuth.instance;
  bool get supportsGoogle =>
      !isDemo &&
      ((kIsWeb && !useSupabase) ||
          (defaultTargetPlatform == TargetPlatform.android &&
              client.isNotEmpty));
  final google = GoogleSignIn.instance;
  Future<void>? _googleReady;
  Future<String?> start() async {
    if (useSupabase) {
      if (project.isNotEmpty) throw StateError('Select only one auth provider');
      return cloud.start();
    }
    if (isDemo) {
      prefs = await SharedPreferences.getInstance();
      return prefs.getString(session);
    }
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        projectId: project,
        apiKey: String.fromEnvironment('FIREBASE_API_KEY'),
        appId: String.fromEnvironment('FIREBASE_APP_ID'),
        messagingSenderId: String.fromEnvironment('FIREBASE_SENDER_ID'),
        authDomain: '$project.firebaseapp.com',
      ),
    );
    return (await firebase.authStateChanges().first)?.email;
  }

  Future<String?> submit(String email, String password, bool signup) async {
    if (useSupabase) return cloud.submit(email, password, signup);
    if (!isDemo) {
      final result = signup
          ? await firebase.createUserWithEmailAndPassword(
              email: email,
              password: password,
            )
          : await firebase.signInWithEmailAndPassword(
              email: email,
              password: password,
            );
      return result.user!.email!;
    }
    final key = 'demo.user.$email';
    final record = email == sample
        ? 'YumeHubDemoEntry:G+cz01D0zCzaVzV1bfbEVYU/dxrw0ezE6zh0oUZTb08='
        : prefs.getString(key);
    if (signup && record != null)
      throw const FormatException(
        'This email already has a demo account. Sign in instead.',
      );
    if (!signup && record == null)
      throw const FormatException('Check your email and password.');
    final random = Random.secure();
    final salt = record?.split(':').first ??
        base64Encode(List.generate(16, (_) => random.nextInt(256)));
    final hash = await compute(_derive, [password, salt]);
    if (signup) {
      if (!await prefs.setString(key, '$salt:$hash'))
        throw const FormatException('Could not save your demo account.');
    } else if (record != '$salt:$hash') {
      throw const FormatException('Check your email and password.');
    }
    return remember(email);
  }

  Future<String> remember(String email) async {
    if (!await prefs.setString(session, email))
      throw const FormatException('Could not save your demo session.');
    return email;
  }

  Future<String> googleLogin() async {
    if (kIsWeb)
      return (await firebase.signInWithPopup(GoogleAuthProvider()))
          .user!
          .email!;
    _googleReady ??= google.initialize(serverClientId: client);
    await _googleReady;
    final account = await google.authenticate();
    if (useSupabase) return cloud.google(account.authentication.idToken!);
    final credential = GoogleAuthProvider.credential(
      idToken: account.authentication.idToken,
    );
    return (await firebase.signInWithCredential(credential)).user!.email!;
  }

  Future<void> reset(String email) => useSupabase
      ? cloud.requestReset(email)
      : firebase.sendPasswordResetEmail(email: email);
  Future<void> logout() async {
    if (useSupabase) return cloud.logout();
    if (isDemo) {
      await prefs.remove(session);
    } else {
      await firebase.signOut();
    }
  }
}

String describeError(Object error) {
  if (error is FormatException) return error.message;
  if (error is AuthException) {
    return switch (error.code) {
      'email_not_confirmed' => 'Verify your email before signing in.',
      'otp_expired' => 'Code invalid or expired. Request another code.',
      'weak_password' => 'Choose a stronger password.',
      'over_email_send_rate_limit' ||
      'over_request_rate_limit' =>
        'Please wait before trying again.',
      _ => 'Check your credentials or verification code and try again.',
    };
  }
  if (error is FirebaseAuthException) {
    return switch (error.code) {
      'network-request-failed' =>
        'Check your internet connection and try again.',
      'email-already-in-use' => 'That email is registered. Try signing in.',
      'invalid-email' => 'Enter a valid email address.',
      'weak-password' => 'Choose a stronger password.',
      'too-many-requests' => 'Too many attempts. Try again later.',
      'operation-not-allowed' =>
        'Enable this provider in Firebase Authentication.',
      'invalid-credential' ||
      'wrong-password' ||
      'user-not-found' =>
        'Check your email and password.',
      _ => 'Authentication failed (${error.code}). Please try again.',
    };
  }
  if (error is GoogleSignInException)
    return 'Google sign-in did not finish. Please try again.';
  return 'Could not connect. Check your setup and try again.';
}
