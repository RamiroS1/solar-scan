import 'dart:convert';
import 'dart:typed_data';

import 'drawing_account.dart';

/// Firma del cliente sobre el link publico.
class ProposalSignature {
  static const maxPngBytes = 200 * 1024;

  final String signerName;
  final DateTime signedAt;
  final Uint8List pngBytes;

  const ProposalSignature({
    required this.signerName,
    required this.signedAt,
    required this.pngBytes,
  });

  bool get isApproved =>
      signerName.isNotEmpty && pngBytes.isNotEmpty;

  static ProposalSignature parse({
    required String signerName,
    required String pngBase64,
    required DateTime signedAt,
  }) {
    final name = signerName.trim();
    if (name.isEmpty) {
      throw const AccountException('Escribe el nombre de quien firma.');
    }
    final raw = pngBase64.trim();
    if (raw.isEmpty) {
      throw const AccountException('Falta la firma.');
    }
    final cleaned = raw.contains(',') ? raw.split(',').last : raw;
    late final Uint8List bytes;
    try {
      bytes = Uint8List.fromList(base64Decode(cleaned));
    } catch (_) {
      throw const AccountException('La firma no es una imagen valida.');
    }
    if (bytes.isEmpty) {
      throw const AccountException('Falta la firma.');
    }
    if (bytes.length > maxPngBytes) {
      throw const AccountException('La firma es demasiado grande.');
    }
    return ProposalSignature(
      signerName: name,
      signedAt: signedAt.toUtc(),
      pngBytes: bytes,
    );
  }

  static ProposalSignature? fromJson(Map<String, dynamic>? json) {
    if (json == null) return null;
    if ((json['status'] as String?) != 'approved') return null;
    final name = (json['signerName'] as String?)?.trim() ?? '';
    final png = json['signaturePng'] as String? ?? '';
    final at = json['signedAt'] as String?;
    if (name.isEmpty || png.isEmpty || at == null) return null;
    return parse(
      signerName: name,
      pngBase64: png,
      signedAt: DateTime.parse(at).toUtc(),
    );
  }

  Map<String, dynamic> toJson() => {
        'status': 'approved',
        'signerName': signerName,
        'signedAt': signedAt.toUtc().toIso8601String(),
        'signaturePng': base64Encode(pngBytes),
      };
}
