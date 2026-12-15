import 'dart:convert';

import 'dart:typed_data';

import '../models.dart';
import 'account_client.dart';
import 'drawing_account.dart';
import 'proposal_signature.dart';
import 'proposal_variant.dart';
import 'system_quote.dart';

/// Copia congelada de una cotizacion para el link publico.
class ProposalShareSnapshot {
  final String customer;
  final String address;
  final String variantName;
  final String moduleName;
  final int panelCount;
  final double kwp;
  final double annualKwh;
  final double capex;
  final double firstYear;
  final double paybackYears;
  final String currency;
  final List<Map<String, dynamic>> bom;
  final List<Map<String, dynamic>> breakdown;

  const ProposalShareSnapshot({
    required this.customer,
    required this.address,
    required this.variantName,
    required this.moduleName,
    required this.panelCount,
    required this.kwp,
    required this.annualKwh,
    required this.capex,
    required this.firstYear,
    required this.paybackYears,
    required this.currency,
    required this.bom,
    required this.breakdown,
  });

  factory ProposalShareSnapshot.of({
    required Project project,
    required Project quoted,
    required ProductionResult production,
    required FinancialResult financial,
  }) {
    final variant = ProposalVariants.selectedOf(project);
    final bom = SystemQuote.buildBom(quoted);
    final breakdown =
        financial.breakdown ?? SystemQuote.buildBreakdown(quoted);
    return ProposalShareSnapshot(
      customer: project.customer,
      address: project.address,
      variantName: variant?.name ?? 'Propuesta',
      moduleName: quoted.module.name,
      panelCount: quoted.panels.length,
      kwp: quoted.kwp,
      annualKwh: production.annual,
      capex: financial.capex,
      firstYear: financial.firstYear,
      paybackYears: financial.payback,
      currency: quoted.finance.currency,
      bom: [
        for (final line in bom)
          if (line.included)
            {
              'category': line.category,
              'description': line.description,
              'quantity': line.quantity,
            },
      ],
      breakdown: [
        for (final line in breakdown.lines)
          {
            'label': line.label,
            'amount': line.amount,
            if (line.detail != null) 'detail': line.detail,
          },
      ],
    );
  }

  Map<String, dynamic> toJson() => {
        'customer': customer,
        'address': address,
        'variantName': variantName,
        'moduleName': moduleName,
        'panelCount': panelCount,
        'kwp': kwp,
        'annualKwh': annualKwh,
        'capex': capex,
        'firstYear': firstYear,
        'paybackYears': paybackYears,
        'currency': currency,
        'bom': bom,
        'breakdown': breakdown,
      };

  factory ProposalShareSnapshot.fromJson(Map<String, dynamic> json) {
    return ProposalShareSnapshot(
      customer: json['customer'] as String? ?? '',
      address: json['address'] as String? ?? '',
      variantName: json['variantName'] as String? ?? 'Propuesta',
      moduleName: json['moduleName'] as String? ?? '',
      panelCount: (json['panelCount'] as num?)?.toInt() ?? 0,
      kwp: (json['kwp'] as num?)?.toDouble() ?? 0,
      annualKwh: (json['annualKwh'] as num?)?.toDouble() ?? 0,
      capex: (json['capex'] as num?)?.toDouble() ?? 0,
      firstYear: (json['firstYear'] as num?)?.toDouble() ?? 0,
      paybackYears: (json['paybackYears'] as num?)?.toDouble() ?? 0,
      currency: json['currency'] as String? ?? 'COP ',
      bom: [
        for (final raw in json['bom'] as List<dynamic>? ?? const [])
          Map<String, dynamic>.from(raw as Map),
      ],
      breakdown: [
        for (final raw in json['breakdown'] as List<dynamic>? ?? const [])
          Map<String, dynamic>.from(raw as Map),
      ],
    );
  }
}

/// Publica el snapshot en Supabase y arma el link del HTML publico.
class ProposalShareClient {
  ProposalShareClient({
    required this.baseUrl,
    required this.apiKey,
    required this.send,
  });

  static const urlFromEnv = String.fromEnvironment('SUPABASE_URL');
  static const keyFromEnv = String.fromEnvironment('SUPABASE_ANON_KEY');

  final String baseUrl;
  final String apiKey;
  final AccountSend send;

  bool get isConfigured => baseUrl.isNotEmpty && apiKey.isNotEmpty;

  static Uri publicUrl({required String baseUrl, required String token}) {
    final root = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    return Uri.parse('$root/functions/v1/proposal-share?t=$token');
  }

  Future<Uri> publish({
    required String accessToken,
    required ProposalShareSnapshot snapshot,
  }) async {
    final uri = Uri.parse(
      '${_root()}/rest/v1/proposal_shares?select=token,id',
    );
    final response = await send(
      'POST',
      uri,
      headers: {
        'apikey': apiKey,
        'Authorization': 'Bearer $accessToken',
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Prefer': 'return=representation',
      },
      body: jsonEncode({'payload': snapshot.toJson()}),
    );
    if (response.status < 200 || response.status >= 300) {
      throw AccountException(_error(response.body));
    }
    final decoded = jsonDecode(response.body);
    final row = decoded is List && decoded.isNotEmpty
        ? decoded.first as Map<String, dynamic>
        : decoded is Map<String, dynamic>
            ? decoded
            : null;
    final token = row?['token'] as String?;
    if (token == null || token.isEmpty) {
      throw const AccountException('No se pudo crear el link.');
    }
    return publicUrl(baseUrl: baseUrl, token: token);
  }

  Future<ProposalSignature?> fetchSignature({required String token}) async {
    final uri = Uri.parse(
      '${_root()}/functions/v1/proposal-share?t=${Uri.encodeQueryComponent(token)}&format=json',
    );
    final response = await send(
      'GET',
      uri,
      headers: {
        'apikey': apiKey,
        'Accept': 'application/json',
      },
    );
    if (response.status < 200 || response.status >= 300) {
      throw AccountException(_error(response.body));
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! Map) return null;
    return ProposalSignature.fromJson(Map<String, dynamic>.from(decoded));
  }

  Future<void> submitSignature({
    required String token,
    required String signerName,
    required Uint8List pngBytes,
  }) async {
    final signature = ProposalSignature.parse(
      signerName: signerName,
      pngBase64: base64Encode(pngBytes),
      signedAt: DateTime.now().toUtc(),
    );
    final uri = Uri.parse(
      '${_root()}/functions/v1/proposal-share?t=${Uri.encodeQueryComponent(token)}',
    );
    final response = await send(
      'POST',
      uri,
      headers: {
        'apikey': apiKey,
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      body: jsonEncode({
        'signerName': signature.signerName,
        'signaturePng': base64Encode(signature.pngBytes),
      }),
    );
    if (response.status < 200 || response.status >= 300) {
      throw AccountException(_error(response.body));
    }
  }

  String _root() => baseUrl.endsWith('/')
      ? baseUrl.substring(0, baseUrl.length - 1)
      : baseUrl;

  String _error(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map) {
        return (decoded['message'] ??
                decoded['error_description'] ??
                decoded['error'] ??
                body)
            .toString();
      }
    } catch (_) {}
    return body.isEmpty ? 'No se pudo publicar la propuesta.' : body;
  }
}
