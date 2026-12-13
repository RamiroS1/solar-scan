/// Teselas satelitales. La URL y el token entran al compilar, no en el código.
///
/// `SATELLITE_TILE_URL` usa `{z}`, `{x}` y `{y}`. Si incluye `{token}`, se
/// sustituye con `SATELLITE_TILE_TOKEN`. Sin URL, la medición sigue en el lienzo.
class SatelliteTiles {
  static const urlFromEnv = String.fromEnvironment('SATELLITE_TILE_URL');
  static const tokenFromEnv = String.fromEnvironment('SATELLITE_TILE_TOKEN');

  static String? template({required String url, required String token}) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return null;
    if (!trimmed.contains('{token}')) return trimmed;
    final secret = token.trim();
    if (secret.isEmpty) return null;
    return trimmed.replaceAll('{token}', secret);
  }

  static String? get configured =>
      template(url: urlFromEnv, token: tokenFromEnv);
}
