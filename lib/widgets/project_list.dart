import 'package:flutter/material.dart';

import '../core.dart';
import '../models.dart';

Color _statusColor(ProjectStatus s) => switch (s) {
      ProjectStatus.draft => T.ink25,
      ProjectStatus.sent => T.sun,
      ProjectStatus.approved => T.go,
      ProjectStatus.installed => T.volt,
    };

/// Filas de proyectos; la seleccionada lleva borde negro.
class ProjectList extends StatelessWidget {
  final List<Project> projects;
  final Project? selected;
  final ValueChanged<Project> onTap;

  const ProjectList({
    super.key,
    required this.projects,
    this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final p in projects) ...[
            Glass(
              key: Key('project-${p.id}'),
              border: identical(p, selected) ? T.ink : null,
              onTap: () => onTap(p),
              child: _row(p),
            ),
            const SizedBox(height: 10),
          ],
        ],
      );

  Widget _row(Project p) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(p.customer,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -.3)),
              ),
              const SizedBox(width: 8),
              Text(p.statusLabel,
                  style: TextStyle(
                      fontFamily: T.mono,
                      fontSize: 9,
                      color: _statusColor(p.status))),
            ],
          ),
          const SizedBox(height: 2),
          Text(p.address.isEmpty ? 'Sin direccion' : p.address,
              style: const TextStyle(fontSize: 12, color: T.ink45)),
          const SizedBox(height: 9),
          Text(
            p.facets.isEmpty
                ? 'Sin medir'
                : '${p.facets.length} agua(s) · ${p.panels.length} paneles · ${p.kwp.toStringAsFixed(2)} kWp',
            style: const TextStyle(
                fontFamily: T.mono, fontSize: 11, color: T.ink70),
          ),
        ],
      );
}
