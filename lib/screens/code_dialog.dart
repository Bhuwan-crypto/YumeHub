import 'package:material_ui/material_ui.dart';

class CodeDialog extends StatefulWidget {
  final bool recovery;
  final bool passwordOnly;
  const CodeDialog(
      {super.key, required this.recovery, this.passwordOnly = false});
  @override
  State<CodeDialog> createState() => _CodeState();
}

class _CodeState extends State<CodeDialog> {
  final form = GlobalKey<FormState>();
  String code = '', password = '';
  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
        title: Text(widget.recovery ? 'Reset password' : 'Verify email'),
        content: Form(
            key: form,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (!widget.passwordOnly) ...[
                const Text(
                    'Enter the code from your email. Check your spam folder if needed.'),
                const SizedBox(height: 12),
                TextFormField(
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Email code'),
                    onChanged: (v) => code = v.trim(),
                    validator: (_) => RegExp(r'^\d{6,10}$').hasMatch(code)
                        ? null
                        : 'Check the code.'),
              ],
              if (widget.recovery) ...[
                const SizedBox(height: 12),
                TextFormField(
                    obscureText: true,
                    enableSuggestions: false,
                    autocorrect: false,
                    decoration:
                        const InputDecoration(labelText: 'New password'),
                    onChanged: (v) => password = v,
                    validator: (_) => password.length >= 8
                        ? null
                        : 'Use 8 or more characters.'),
              ],
            ])),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () {
                if (form.currentState!.validate())
                  Navigator.pop(context, (code: code, password: password));
              },
              child: const Text('Confirm')),
        ],
      );
}
