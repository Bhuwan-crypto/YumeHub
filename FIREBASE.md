# YumeHub authentication

Run normally for local practice. Use disposable test credentials only. Local demo sessions are stored on this device and are not a security boundary. There is no email recovery for demo accounts.

## Android cloud setup

1. In Firebase Console, create or select a project on Spark. Register Android package com.example.first_app. Add the SHA-1 and SHA-256 fingerprints reported by running gradlew.bat signingReport in the android folder.
2. In Authentication, enable Email/Password and Google. Set a support email. Find the Web OAuth client ID in Google provider settings.
3. Download the updated google-services.json for reference. In a JSON file outside the project, enter the following client configuration. Replace all placeholders. Never use a service account key or OAuth secret.

```json
{
 "FIREBASE_PROJECT_ID":"project_info.project_id",
 "FIREBASE_SENDER_ID":"project_info.project_number",
 "FIREBASE_APP_ID":"client.client_info.mobilesdk_app_id",
 "FIREBASE_API_KEY":"client.api_key.current_key",
 "GOOGLE_WEB_CLIENT_ID":"web OAuth client ID (client_type 3)"
}
```

4. Run `flutter run --dart-define-from-file=C:\path\yumehub.json` or add that flag to toolArgs in the VS Code Dart launch configuration. Fully restart when changing modes. The app uses explicit FirebaseOptions. The Google button appears on Android with the web client ID set.
5. Verify signup, relaunch, sign out, password reset email and Google login on the configured device. Use platform-specific Firebase app IDs for other targets. No Firestore or paid services are needed for this phase.

