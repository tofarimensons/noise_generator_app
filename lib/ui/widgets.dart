import 'package:flutter/material.dart';

import 'theme.dart';

// NameDialog is copied from led_music_ble_app.

/// Section heading in spaced small capitals between a brass rivet and a
/// bronze rule.
class SectionTitle extends StatelessWidget {
  final String text;
  const SectionTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 10),
      child: Row(
        children: [
          Container(width: 6, height: 6, color: brass),
          const SizedBox(width: 10),
          Text(
            text.toUpperCase(),
            style: theme.textTheme.labelLarge?.copyWith(color: brass, letterSpacing: 2.5),
          ),
          const SizedBox(width: 12),
          const Expanded(child: Divider(color: dirtyBronze)),
        ],
      ),
    );
  }
}

/// Small explanatory text under a section title.
class HelpText extends StatelessWidget {
  final String text;
  const HelpText(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Text(
        text,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontStyle: FontStyle.italic,
        ),
      ),
    );
  }
}

/// Asks for a name that isn't in [taken].
class NameDialog extends StatefulWidget {
  final String title;
  final String initial;
  final Set<String> taken;
  final String? helper;
  const NameDialog({super.key, required this.title, required this.initial, this.taken = const {}, this.helper});

  @override
  State<NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<NameDialog> {
  late final _text = TextEditingController(text: widget.initial)
    ..selection = TextSelection(baseOffset: 0, extentOffset: widget.initial.length);

  String get _name => _text.text.trim();
  bool get _valid => _name.isNotEmpty && !widget.taken.contains(_name);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _submit() {
    if (_valid) Navigator.pop(context, _name);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        content: TextField(
          controller: _text,
          autofocus: true,
          decoration: InputDecoration(
            labelText: 'Name',
            helperText: widget.helper,
            errorText: widget.taken.contains(_name) ? 'This name is already used' : null,
          ),
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _submit(),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: _valid ? _submit : null, child: const Text('Save')),
        ],
      );
}
