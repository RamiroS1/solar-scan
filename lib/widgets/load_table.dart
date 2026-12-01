import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core.dart';
import '../domain/load_sizing.dart';
import '../models.dart';

/// Tabla editable de equipos. Cada cambio avisa al padre de inmediato.
class LoadTable extends StatefulWidget {
  final List<LoadItem> items;
  final double simultaneity;
  final ValueChanged<List<LoadItem>> onChanged;
  final ValueChanged<double> onSimultaneity;

  const LoadTable({
    super.key,
    required this.items,
    required this.simultaneity,
    required this.onChanged,
    required this.onSimultaneity,
  });

  @override
  State<LoadTable> createState() => _LoadTableState();
}

class _LoadTableState extends State<LoadTable> {
  List<LoadPreset> _presets = [];
  var _seq = 0;

  @override
  void initState() {
    super.initState();
    rootBundle.loadString('assets/data/load_presets.json').then((raw) {
      if (!mounted) return;
      setState(() => _presets = decodeLoadPresets(raw));
    }).catchError((_) {});
  }

  void _emit() => widget.onChanged(List<LoadItem>.from(widget.items));

  @override
  Widget build(BuildContext context) {
    final daily = LoadSizing.dailyWh(widget.items);
    final demand = LoadSizing.demandKw(
      widget.items,
      simultaneity: widget.simultaneity,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Label('cuadro de cargas'),
        const SizedBox(height: 6),
        const Text(
          'Potencias sugeridas sin ficha: se pueden editar. La fuente dice "sin verificar".',
          style: TextStyle(fontSize: 11, color: T.ink70),
        ),
        const SizedBox(height: 8),
        for (final item in widget.items) ...[
          _LoadRow(
            key: ValueKey(item.id),
            item: item,
            onChanged: _emit,
            onDelete: () {
              widget.items.removeWhere((e) => e.id == item.id);
              _emit();
            },
          ),
          const SizedBox(height: 6),
        ],
        Row(children: [
          Expanded(
            child: DropdownButton<LoadPreset>(
              isExpanded: true,
              hint: const Text('Agregar equipo comun',
                  style: TextStyle(fontSize: 13)),
              underline: const SizedBox(),
              items: [
                for (final preset in _presets)
                  DropdownMenuItem(
                    value: preset,
                    child: Text('${preset.name} · ${preset.watts.round()} W',
                        style: const TextStyle(fontSize: 13)),
                  ),
              ],
              onChanged: (preset) {
                if (preset == null) return;
                widget.items.add(preset.toItem('${preset.id}-${_seq++}'));
                _emit();
              },
            ),
          ),
          TextButton(
            onPressed: () {
              widget.items.add(LoadItem(
                id: DateTime.now().microsecondsSinceEpoch.toString(),
                name: 'Equipo',
                watts: 0,
                hoursPerDay: 1,
              ));
              _emit();
            },
            child: const Text('Otro'),
          ),
        ]),
        const SizedBox(height: 6),
        Text(
          '${daily.round()} Wh/dia · ${LoadSizing.monthlyKwh(widget.items).toStringAsFixed(1)} kWh/mes',
          style: const TextStyle(
              fontFamily: T.mono, fontSize: 11.5, fontWeight: FontWeight.w700),
        ),
        Text(
          'Carga instalada ${LoadSizing.installedKw(widget.items).toStringAsFixed(2)} kW · '
          'demanda ${demand.toStringAsFixed(2)} kW',
          style: const TextStyle(fontFamily: T.mono, fontSize: 11, color: T.ink70),
        ),
        Row(children: [
          const Expanded(
            child: Text('Simultaneidad',
                style: TextStyle(fontSize: 11.5, color: T.ink45)),
          ),
          SizedBox(
            width: 72,
            child: TextFormField(
              initialValue: widget.simultaneity.toString(),
              textAlign: TextAlign.right,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(fontFamily: T.mono, fontSize: 13),
              decoration: const InputDecoration(isDense: true),
              onChanged: (raw) {
                final value = double.tryParse(raw.replaceAll(',', '.'));
                if (value == null || value < 0 || value > 1) return;
                widget.onSimultaneity(value);
              },
            ),
          ),
        ]),
      ],
    );
  }
}

class _LoadRow extends StatelessWidget {
  final LoadItem item;
  final VoidCallback onChanged;
  final VoidCallback onDelete;

  const _LoadRow({
    super.key,
    required this.item,
    required this.onChanged,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(.72),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: T.edge),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: TextFormField(
                initialValue: item.name,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                decoration: const InputDecoration(isDense: true, border: InputBorder.none),
                onChanged: (v) {
                  item.name = v;
                  onChanged();
                },
              ),
            ),
            IconButton(
              onPressed: onDelete,
              icon: const Icon(Icons.close, size: 16),
            ),
          ]),
          Text(item.source,
              style: const TextStyle(fontSize: 10, color: T.ink45)),
          const SizedBox(height: 4),
          Row(children: [
            _num('Cant.', item.quantity.toString(), (v) {
              item.quantity = v.round().clamp(0, 999);
              onChanged();
            }),
            _num('W', item.watts.toString(), (v) {
              item.watts = v;
              onChanged();
            }),
            _num('h/dia', item.hoursPerDay.toString(), (v) {
              item.hoursPerDay = v;
              onChanged();
            }),
            _num('d/sem', item.daysPerWeek.toString(), (v) {
              item.daysPerWeek = v.clamp(0, 7);
              onChanged();
            }),
          ]),
        ],
      ),
    );
  }

  Widget _num(String label, String initial, ValueChanged<double> onValue) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.only(right: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: const TextStyle(fontSize: 9, color: T.ink45)),
            TextFormField(
              initialValue: initial,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(fontFamily: T.mono, fontSize: 13),
              decoration: const InputDecoration(isDense: true),
              onChanged: (raw) {
                final value = double.tryParse(raw.replaceAll(',', '.'));
                if (value == null) return;
                onValue(value);
              },
            ),
          ],
        ),
      ),
    );
  }
}
