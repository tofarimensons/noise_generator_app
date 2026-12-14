import 'package:flutter/material.dart';

// SectionTitle, LabeledSlider and NameDialog are copied from led_music_ble_app.

class SectionTitle extends StatelessWidget {
  final String text;
  const SectionTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
        child: Text(text, style: Theme.of(context).textTheme.titleMedium),
      );
}

/// Labelled slider with the current value and a one-line explanation.
class LabeledSlider extends StatelessWidget {
  final String label;
  final String valueText;
  final String? help;
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final ValueChanged<double> onChanged;

  const LabeledSlider({
    super.key,
    required this.label,
    required this.valueText,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.divisions,
    this.help,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: theme.textTheme.bodyLarge)),
              Text(valueText, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.primary)),
            ],
          ),
          if (help != null)
            Text(help!, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            divisions: divisions,
            onChanged: onChanged,
          ),
        ],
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
