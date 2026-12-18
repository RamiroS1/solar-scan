/// Redes de baja tensión del cliente en Colombia.
///
/// La lista vive solo aquí para poder ampliarla.
enum GridType {
  mono120('Monofásica 120 V'),
  split120_240('Bifásica 120/240 V'),
  tri208_120('Trifásica 208/120 V'),
  tri220_127('Trifásica 220/127 V');

  const GridType(this.label);

  final String label;

  static GridType? fromName(String? name) {
    for (final g in values) {
      if (g.name == name) return g;
    }
    return null;
  }
}
