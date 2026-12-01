import 'package:flutter/material.dart';

import '../core.dart';
import '../domain/system_losses.dart';

/// Factores de pérdida editables. El total que se muestra es el producto.
class LossEditor extends StatefulWidget {
  final SystemLosses losses;
  final ValueChanged<SystemLosses> onChanged;

  const LossEditor({
    super.key,
    required this.losses,
    required this.onChanged,
  });

  @override
  State<LossEditor> createState() => _LossEditorState();
}

class _LossEditorState extends State<LossEditor> {
  late final Map<String, TextEditingController> _fields;

  @override
  void initState() {
    super.initState();
    _fields = {
      for (final entry in widget.losses.entries)
        entry.key: TextEditingController(text: entry.value.toStringAsFixed(3)),
    };
  }

  @override
  void dispose() {
    for (final controller in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final percent = (widget.losses.lossFraction * 100).toStringAsFixed(1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Label('perdidas del sistema'),
        const SizedBox(height: 4),
        Text(
          'Combinadas $percent %. Cada cifra es lo que se conserva, no lo que se pierde.',
          style: const TextStyle(fontSize: 11, color: T.ink70),
        ),
        const SizedBox(height: 8),
        for (final entry in widget.losses.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(children: [
              Expanded(
                child: Text(entry.label,
                    style: const TextStyle(fontSize: 12.5, color: T.ink45)),
              ),
              SizedBox(
                width: 72,
                child: TextField(
                  controller: _fields[entry.key],
                  textAlign: TextAlign.right,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  style: const TextStyle(fontFamily: T.mono, fontSize: 13),
                  decoration: const InputDecoration(isDense: true),
                  onChanged: (raw) {
                    final value = double.tryParse(raw.replaceAll(',', '.'));
                    if (value == null || value <= 0 || value > 1) return;
                    widget.onChanged(widget.losses.withKey(entry.key, value));
                  },
                ),
              ),
            ]),
          ),
      ],
    );
  }
}
