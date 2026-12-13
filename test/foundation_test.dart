import 'package:first_app/screens/about.dart';
import 'package:first_app/screens/code_dialog.dart';
import 'package:first_app/services/cloud_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('About destinations restrict external schemes', () {
    expect(
        publicDestination('mailto:apexbhuwan@gmail.com?subject=Feedback')
            ?.scheme,
        'mailto');
    expect(publicDestination('https://github.com/Bhuwan-crypto')?.host,
        'github.com');
    for (final url in [
      '',
      'http://example.org',
      'file:///data',
      'javascript:void(0)',
      'https://user@example.org'
    ]) {
      expect(publicDestination(url), isNull);
    }
  });
  test('Cloud configuration rejects partial, secret and insecure settings', () {
    const token = 'sb_publishable_test';
    expect(CloudAuth.valid('https://example.supabase.co', token), isTrue);
    expect(CloudAuth.valid('', token), isFalse);
    expect(CloudAuth.valid('http://example.supabase.co', token), isFalse);
    expect(CloudAuth.valid('https://example.supabase.co', 'sb_secret_test'),
        isFalse);
  });
  for (final recovery in [false, true]) {
    testWidgets('Code form validation, recovery = $recovery', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
          MaterialApp(home: Scaffold(body: CodeDialog(recovery: recovery))));
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(find.text('Check the code.'), findsOneWidget);
      expect(find.text('Use 8 or more characters.'),
          recovery ? findsOneWidget : findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
