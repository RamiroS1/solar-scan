import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'domain/catalog_validation.dart';
import 'domain/dc_ac.dart';
import 'domain/load_sizing.dart';
import 'domain/loan_quote.dart';
import 'domain/proposal_signature.dart';
import 'domain/solar_site.dart';
import 'domain/system_quote.dart';
import 'models.dart';
import 'services.dart';

const _months = ['E', 'F', 'M', 'A', 'M', 'J', 'J', 'A', 'S', 'O', 'N', 'D'];

/// Texto que la fuente base del PDF puede dibujar.
String pdfSafeText(String text) {
  const map = {
    '\u2014': '-',
    '\u2013': '-',
    '\u2012': '-',
    '\u2212': '-',
    '\u201c': '"',
    '\u201d': '"',
    '\u201e': '"',
    '\u2018': "'",
    '\u2019': "'",
    '\u201a': "'",
    '\u2026': '...',
    '\u2022': '-',
    '\u00a0': ' ',
  };
  final out = StringBuffer();
  for (final rune in text.runes) {
    final char = String.fromCharCode(rune);
    final mapped = map[char];
    if (mapped != null) {
      out.write(mapped);
    } else if (rune <= 0xff) {
      out.write(char);
    } else {
      out.write('?');
    }
  }
  return out.toString();
}

Future<Uint8List> buildProposalPdf({
  required Project project,
  required ProductionResult production,
  required FinancialResult financial,
  String companyName = 'SolarScan',
  String companyContact = 'Valores en COP',
  bool accountHasBalance = false,
  bool compress = true,
  ProposalSignature? signature,
}) async {
  final doc = pw.Document(compress: compress);
  final diagram = SingleLineDiagram.of(
    project,
    accountHasBalance: accountHasBalance,
  );
  final primary = PdfColor.fromInt(0xFF2563EB);
  final accent = PdfColor.fromInt(0xFFFFA51F);
  final cur = project.finance.currency;
  final now = DateTime.now();
  final date = '${now.day.toString().padLeft(2, '0')}/'
      '${now.month.toString().padLeft(2, '0')}/${now.year}';

  final totalArea =
      project.facets.fold<double>(0, (a, f) => a + Geo.facetArea(f));
  final usedArea = project.panels.length * project.module.areaM2;
  final bom = SystemQuote.buildBom(project);
  final breakdown = financial.breakdown ?? SystemQuote.buildBreakdown(project);
  final inv = SystemQuote.resolveInverter(project);
  final site = project.solarSite;
  final hints = ProjectFinanceHints(
    selfConsumption: project.finance.selfConsumption,
    degradation: project.finance.degradation,
  );
  final assumptions = [
    ...SolarSiteResolver.assumptionLines(
      site,
      hints,
      losses: project.losses,
      shadeLines: production.shadeLines,
    ),
    DcAc.describe(project),
    ...StringPlan.assumptionLines(project),
  ];

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(36, 32, 36, 40),
      header: (ctx) => pw.Container(
        padding: const pw.EdgeInsets.only(bottom: 8),
        margin: const pw.EdgeInsets.only(bottom: 14),
        decoration: pw.BoxDecoration(
          border: pw.Border(bottom: pw.BorderSide(color: primary, width: 2)),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(pdfSafeText(companyName),
                style: pw.TextStyle(
                    fontSize: 15,
                    fontWeight: pw.FontWeight.bold,
                    color: primary)),
            pw.Text(date,
                style:
                    const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
          ],
        ),
      ),
      footer: (ctx) => pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
              '${pdfSafeText(companyName)}  ·  ${pdfSafeText(companyContact)}',
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
          pw.Text('${ctx.pageNumber}/${ctx.pagesCount}',
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
        ],
      ),
      build: (ctx) => [
        pw.Text('Propuesta de sistema fotovoltaico',
            style: pw.TextStyle(fontSize: 21, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 4),
        pw.Text(
            '${pdfSafeText(project.customer)}   ·   ${pdfSafeText(project.address)}',
            style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700)),
        if (project.phone.isNotEmpty)
          pw.Text('Tel: ${pdfSafeText(project.phone)}',
              style:
                  const pw.TextStyle(fontSize: 10, color: PdfColors.grey600)),
        pw.SizedBox(height: 18),
        pw.Row(children: [
          _kpi('kWp STC', '${project.kwp.toStringAsFixed(2)} kWp', accent),
          _kpi('kW AC', '${inv.acKwForDisplay.toStringAsFixed(1)} kW', accent),
          _kpi('kWh/año', '${production.annual.round()}', accent),
          _kpi(
              'Retorno',
              financial.payback >= 0
                  ? '${financial.payback.toStringAsFixed(1)} años'
                  : 'n/d',
              accent),
        ]),
        pw.SizedBox(height: 20),
        _title('¿Qué incluye tu sistema?', primary),
        _table(bom
            .map((b) => [
                  b.category,
                  b.included
                      ? '${pdfSafeText(b.description)} (${b.quantity})'
                      : pdfSafeText(b.description),
                ])
            .toList()),
        pw.SizedBox(height: 18),
        _title('Resumen técnico', primary),
        _table([
          [
            'Módulo',
            '${pdfSafeText(project.module.name)} (${project.module.verification})'
          ],
          ['Potencia por módulo', '${project.module.wp.round()} Wp'],
          ['Cantidad de módulos', '${project.panels.length}'],
          ['Potencia instalada (kWp)', '${project.kwp.toStringAsFixed(2)} kWp'],
          ['Red', project.gridType?.label ?? 'sin definir'],
          [
            'Inversor propuesto',
            '${pdfSafeText(inv.name)} (${inv.acKw.toStringAsFixed(1)} kW AC)',
          ],
          if (project.system.includeBattery)
            [
              'Batería',
              project.system.battery?.name ?? 'Incluida',
            ],
          ['Superficies medidas', '${project.facets.length}'],
          ['Área de techo', '${totalArea.toStringAsFixed(1)} m²'],
          ['Área ocupada por módulos', '${usedArea.toStringAsFixed(1)} m²'],
          if (project.targetAreaM2 != null)
            ['Área objetivo', '${project.targetAreaM2!.toStringAsFixed(0)} m²'],
          [
            'Rendimiento específico',
            '${production.specificYield.round()} kWh/kWp/año'
          ],
          [
            'Distribución',
            '${project.panels.length} módulos sobre ${usedArea.toStringAsFixed(1)} m²',
          ],
        ]),
        pw.SizedBox(height: 18),
        _title('Desglose de inversión', primary),
        _table([
          ...breakdown.lines.map((l) => [
                l.detail != null
                    ? pdfSafeText('${l.label} (${l.detail})')
                    : pdfSafeText(l.label),
                '$cur${money(l.amount)}',
              ]),
          ['Total', '$cur${money(breakdown.total)}'],
        ]),
        pw.SizedBox(height: 18),
        _title('Supuestos del cálculo', primary),
        _table(assumptions.map((a) {
          final parts = a.split(': ');
          return parts.length > 1
              ? [parts.first, parts.sublist(1).join(': ')]
              : [a, ''];
        }).toList()),
        if (project.consumptionMode == ConsumptionMode.loads &&
            project.loads.isNotEmpty) ...[
          pw.SizedBox(height: 18),
          _title('Cuadro de cargas', primary),
          _table([
            for (final item in project.loads)
              [
                pdfSafeText(item.name),
                '${item.quantity} x ${item.watts.round()} W, '
                    '${item.hoursPerDay.toStringAsFixed(1)} h, '
                    '${item.daysPerWeek.toStringAsFixed(0)} d/sem',
              ],
            [
              'Energía diaria',
              '${LoadSizing.dailyWh(project.loads).round()} Wh',
            ],
            [
              'Energía mensual',
              '${LoadSizing.monthlyKwh(project.loads).toStringAsFixed(1)} kWh',
            ],
            [
              'Carga instalada',
              '${LoadSizing.installedKw(project.loads).toStringAsFixed(2)} kW',
            ],
            [
              'Demanda máxima',
              '${LoadSizing.demandKw(project.loads, simultaneity: project.simultaneity).toStringAsFixed(2)} kW',
            ],
          ]),
          pw.Text(
            'Simultaneidad ${project.simultaneity.toStringAsFixed(2)}. '
            'Las potencias marcadas sin verificar las escribió el proyecto.',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
          ),
        ],
        pw.SizedBox(height: 18),
        _title('Producción estimada por mes', primary),
        _bars(production.monthly, primary),
        pw.SizedBox(height: 6),
        if (project.annualConsumptionKwh > 0)
          pw.Text(
            'Cubre aproximadamente el '
            '${(production.annual / project.annualConsumptionKwh * 100).round()} % '
            'del consumo anual declarado (${project.annualConsumptionKwh.round()} kWh).',
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
          ),
        pw.SizedBox(height: 18),
        _title('Análisis económico', primary),
        _table([
          ['Inversión total', '$cur${money(financial.capex)}'],
          [
            'Tarifa considerada',
            '$cur${project.finance.tariffPerKwh.toStringAsFixed(2)} / kWh'
          ],
          [
            'Alza tarifaria anual',
            '${(project.finance.escalation * 100).toStringAsFixed(1)} %'
          ],
          ['Ahorro primer año', '$cur${money(financial.firstYear)}'],
          [
            'Retorno de inversión',
            financial.payback >= 0
                ? '${financial.payback.toStringAsFixed(1)} años'
                : 'No retorna en el horizonte'
          ],
          [
            'Ahorro a ${project.finance.horizonYears} años',
            '$cur${money(financial.cumulative)}'
          ],
          ['VPN', '$cur${money(financial.npv)}'],
          [
            'TIR',
            financial.irr != null
                ? '${(financial.irr! * 100).toStringAsFixed(1)} %'
                : 'n/d'
          ],
        ]),
        ..._loanPdfBlocks(
          project: project,
          capex: financial.capex,
          currency: cur,
          primary: primary,
        ),
        pw.SizedBox(height: 20),
        pw.Text(
          'kWp = potencia del hardware. kWh/año = producción estimada según '
          'irradiancia regional. Estimación basada en condiciones declaradas; '
          'la produccion real puede variar por clima, sombreado y hábitos. '
          'La tasa del crédito la declara el instalador; no es una cifra de mercado.',
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
        ),
      ],
    ),
  );

  final plan = RoofPlanSheet.of(project);
  if (plan.facets.isEmpty) {
    doc.addPage(_roofPlanPage(
      project: project,
      companyName: companyName,
      sheet: plan,
      facet: null,
    ));
  } else {
    for (final facet in plan.facets) {
      doc.addPage(_roofPlanPage(
        project: project,
        companyName: companyName,
        sheet: plan,
        facet: facet,
      ));
    }
  }

  doc.addPage(_unifilarPage(
    project: project,
    diagram: diagram,
    companyName: companyName,
  ));

  if (signature != null) {
    doc.addPage(_signaturePage(
      project: project,
      companyName: companyName,
      signature: signature,
    ));
  }

  return doc.save();
}

pw.Page _signaturePage({
  required Project project,
  required String companyName,
  required ProposalSignature signature,
}) {
  final when = signature.signedAt.toUtc();
  final stamp = '${when.year.toString().padLeft(4, '0')}-'
      '${when.month.toString().padLeft(2, '0')}-'
      '${when.day.toString().padLeft(2, '0')} '
      '${when.hour.toString().padLeft(2, '0')}:'
      '${when.minute.toString().padLeft(2, '0')} UTC';
  final image = pw.MemoryImage(signature.pngBytes);
  return pw.Page(
    margin: const pw.EdgeInsets.fromLTRB(36, 32, 36, 36),
    build: (context) => pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text('Aceptación del cliente',
            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 2),
        pw.Text(
          '${pdfSafeText(companyName)} - ${pdfSafeText(project.customer)} - ${pdfSafeText(project.address)}',
          style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
        ),
        pw.SizedBox(height: 16),
        pw.Text('APROBADO',
            style: pw.TextStyle(
                fontSize: 14,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.green800)),
        pw.SizedBox(height: 8),
        pw.Text('Firmado por: ${pdfSafeText(signature.signerName)}',
            style: const pw.TextStyle(fontSize: 11)),
        pw.Text('Fecha: $stamp', style: const pw.TextStyle(fontSize: 11)),
        pw.SizedBox(height: 16),
        pw.Container(
          width: 360,
          height: 140,
          padding: const pw.EdgeInsets.all(8),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.grey400, width: 1),
          ),
          child: pw.Image(image, fit: pw.BoxFit.contain),
        ),
        pw.Spacer(),
        pw.Text(
          'Firma electrónica capturada en el link publico de la propuesta.',
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
        ),
      ],
    ),
  );
}

List<pw.Widget> _loanPdfBlocks({
  required Project project,
  required double capex,
  required String currency,
  required PdfColor primary,
}) {
  final loan = LoanQuote.of(
    principal: capex,
    termMonths: project.finance.loanTermMonths,
    annualRate: project.finance.loanAnnualRate,
  );
  if (loan == null) return const [];
  return [
    pw.SizedBox(height: 18),
    _title('Contado vs crédito', primary),
    _table([
      ['Contado (una sola cuota)', '$currency${money(capex)}'],
      ['Cuota mensual', '$currency${money(loan.monthlyPayment)}'],
      [
        'Plazo',
        '${loan.termMonths} meses',
      ],
      [
        'Tasa efectiva anual',
        '${(loan.annualRate * 100).toStringAsFixed(1)} %',
      ],
      ['Total financiado', '$currency${money(loan.totalPaid)}'],
      if (loan.interestTotal > 0)
        ['Intereses vs contado', '$currency${money(loan.interestTotal)}'],
    ]),
  ];
}

pw.Page _roofPlanPage({
  required Project project,
  required String companyName,
  required RoofPlanSheet sheet,
  required FacetPlan? facet,
}) {
  return pw.Page(
    margin: const pw.EdgeInsets.fromLTRB(36, 32, 36, 36),
    build: (context) => pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text('Plano de módulos',
            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 2),
        pw.Text(
          '${pdfSafeText(companyName)} - ${pdfSafeText(project.customer)} - ${pdfSafeText(project.address)}',
          style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
        ),
        pw.SizedBox(height: 12),
        if (facet == null)
          pw.Text(sheet.legend.single, style: const pw.TextStyle(fontSize: 10))
        else ...[
          pw.Text(
            '${pdfSafeText(facet.name)}: ${facet.moduleCount} módulos, '
            '${facet.moduleAreaM2.toStringAsFixed(2)} m² de módulo, '
            '${facet.facetAreaM2.toStringAsFixed(2)} m² medidos',
            style: const pw.TextStyle(fontSize: 9),
          ),
          pw.SizedBox(height: 6),
          pw.SizedBox(
            height: 420,
            child: pw.CustomPaint(
              size: const PdfPoint(520, 420),
              painter: (canvas, size) => _paintFacetPlan(canvas, size, facet),
            ),
          ),
        ],
        pw.Spacer(),
        for (final line in sheet.legend)
          pw.Text(line,
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey800)),
      ],
    ),
  );
}

void _paintFacetPlan(PdfGraphics canvas, PdfPoint size, FacetPlan facet) {
  final points = [
    ...facet.outline,
    for (final ring in facet.obstacles) ...ring,
    for (final ring in facet.modules) ...ring,
  ];
  if (points.isEmpty) return;
  final (minB, maxB) = Geo.bounds(points);
  final spanX = math.max(maxB.dx - minB.dx, 0.1);
  final spanY = math.max(maxB.dy - minB.dy, 0.1);
  const pad = 12.0;
  final scale = math.min(
    math.max(size.x - pad * 2, 1) / spanX,
    math.max(size.y - pad * 2, 1) / spanY,
  );
  final ox = (size.x - spanX * scale) / 2;
  final oy = (size.y - spanY * scale) / 2;
  Offset map(Offset point) => Offset(
        ox + (point.dx - minB.dx) * scale,
        oy + (point.dy - minB.dy) * scale,
      );

  void ring(List<Offset> poly, PdfColor fill, PdfColor stroke, double width) {
    if (poly.length < 2) return;
    canvas
      ..setFillColor(fill)
      ..setStrokeColor(stroke)
      ..setLineWidth(width);
    final start = map(poly.first);
    canvas.moveTo(start.dx, start.dy);
    for (final point in poly.skip(1)) {
      final next = map(point);
      canvas.lineTo(next.dx, next.dy);
    }
    if (poly.length >= 3) {
      canvas.fillAndStrokePath(close: true);
    } else {
      canvas.strokePath();
    }
  }

  ring(facet.outline, PdfColors.blue100, PdfColors.blue, 1.4);
  for (final obstacle in facet.obstacles) {
    ring(obstacle, PdfColors.red100, PdfColors.red, 1);
  }
  for (final module in facet.modules) {
    ring(module, PdfColors.blue800, PdfColors.white, 0.6);
  }
}

pw.Page _unifilarPage({
  required Project project,
  required SingleLineDiagram diagram,
  required String companyName,
}) {
  return pw.Page(
    pageTheme: pw.PageTheme(
      margin: const pw.EdgeInsets.fromLTRB(36, 32, 36, 36),
      buildForeground: diagram.preview
          ? (context) => pw.Watermark.text(
                SingleLineDiagram.watermark,
                style: pw.TextStyle(
                  color: PdfColors.grey400,
                  fontSize: 42,
                  fontWeight: pw.FontWeight.bold,
                ),
              )
          : null,
    ),
    build: (context) => pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text('Diagrama unifilar',
            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 2),
        pw.Text(
          '${pdfSafeText(companyName)} - ${pdfSafeText(project.customer)} - ${pdfSafeText(project.address)}',
          style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
        ),
        pw.SizedBox(height: 12),
        for (var i = 0; i < diagram.chain.length; i++) ...[
          _unifilarNode(diagram.chain[i]),
          if (i < diagram.chain.length - 1) _rail(),
        ],
        _rail(),
        _unifilarNode(diagram.loads),
        if (diagram.battery != null) ...[
          _rail(),
          _unifilarNode(diagram.battery!),
        ],
        pw.SizedBox(height: 12),
        ...diagram.notes.map(
          (note) => pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 3),
            child: pw.Text(note,
                style: const pw.TextStyle(
                    fontSize: 7.5, color: PdfColors.grey800)),
          ),
        ),
        pw.Spacer(),
        pw.Text('Profesional responsable: ____________________',
            style: const pw.TextStyle(fontSize: 9)),
        pw.SizedBox(height: 6),
        pw.Text('Matrícula: ____________________',
            style: const pw.TextStyle(fontSize: 9)),
      ],
    ),
  );
}

pw.Widget _rail() => pw.Container(
      width: 1.2,
      height: 8,
      margin: const pw.EdgeInsets.only(left: 15),
      color: PdfColors.black,
    );

pw.Widget _unifilarNode(SingleLineNode node) {
  return pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      _symbol(node.kind),
      pw.SizedBox(width: 8),
      pw.Expanded(
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              '${pdfSafeText(node.title)} - ${pdfSafeText(node.statusLabel)}',
              style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
            ),
            ...node.lines.map(
              (line) => pw.Text(pdfSafeText(line),
                  style: const pw.TextStyle(
                      fontSize: 8, color: PdfColors.grey800)),
            ),
          ],
        ),
      ),
    ],
  );
}

pw.Widget _symbol(SingleLineKind kind) {
  return switch (kind) {
    SingleLineKind.pvArray => _box('FV'),
    SingleLineKind.dcDisconnect ||
    SingleLineKind.acProtection =>
      _switchSymbol(),
    SingleLineKind.inverter => _box('=/~'),
    SingleLineKind.meter => _circle('Wh'),
    SingleLineKind.grid => _circle('~'),
    SingleLineKind.loads => _box('C'),
    SingleLineKind.battery => _box('B'),
  };
}

pw.Widget _box(String mark) => pw.Container(
      width: 32,
      height: 22,
      alignment: pw.Alignment.center,
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.black, width: 1),
      ),
      child: pw.Text(mark, style: const pw.TextStyle(fontSize: 8)),
    );

pw.Widget _circle(String mark) => pw.Container(
      width: 32,
      height: 22,
      alignment: pw.Alignment.center,
      decoration: pw.BoxDecoration(
        shape: pw.BoxShape.circle,
        border: pw.Border.all(color: PdfColors.black, width: 1),
      ),
      child: pw.Text(mark, style: const pw.TextStyle(fontSize: 7)),
    );

pw.Widget _switchSymbol() => pw.Container(
      width: 32,
      height: 22,
      alignment: pw.Alignment.center,
      child: pw.Column(
        mainAxisAlignment: pw.MainAxisAlignment.center,
        children: [
          pw.Container(
            width: 12,
            height: 1.2,
            margin: const pw.EdgeInsets.only(left: 12, bottom: 2),
            color: PdfColors.black,
          ),
          pw.Container(width: 22, height: 1.2, color: PdfColors.black),
        ],
      ),
    );

pw.Widget _title(String text, PdfColor color) => pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 8),
      child: pw.Text(text.toUpperCase(),
          style: pw.TextStyle(
              fontSize: 10,
              letterSpacing: 1.1,
              fontWeight: pw.FontWeight.bold,
              color: color)),
    );

pw.Widget _kpi(String label, String value, PdfColor accent) => pw.Expanded(
      child: pw.Container(
        margin: const pw.EdgeInsets.only(right: 8),
        padding: const pw.EdgeInsets.symmetric(vertical: 11, horizontal: 9),
        decoration: pw.BoxDecoration(
          color: PdfColors.grey100,
          border: pw.Border(left: pw.BorderSide(color: accent, width: 3)),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(label,
                style:
                    const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
            pw.SizedBox(height: 3),
            pw.Text(value,
                style:
                    pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
          ],
        ),
      ),
    );

pw.Widget _table(List<List<String>> rows) => pw.Table(
      border: pw.TableBorder.symmetric(
          inside: const pw.BorderSide(color: PdfColors.grey300, width: .5)),
      columnWidths: const {
        0: pw.FlexColumnWidth(2),
        1: pw.FlexColumnWidth(2),
      },
      children: rows
          .map((r) => pw.TableRow(children: [
                pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 5),
                  child: pw.Text(pdfSafeText(r[0]),
                      style: const pw.TextStyle(
                          fontSize: 9.5, color: PdfColors.grey800)),
                ),
                pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 5),
                  child: pw.Text(pdfSafeText(r[1]),
                      style: pw.TextStyle(
                          fontSize: 9.5, fontWeight: pw.FontWeight.bold)),
                ),
              ]))
          .toList(),
    );

pw.Widget _bars(List<double> values, PdfColor color) {
  if (values.isEmpty) return pw.SizedBox();
  final maxV = values.reduce((a, b) => a > b ? a : b);
  return pw.SizedBox(
    height: 120,
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.end,
      children: List.generate(values.length, (i) {
        final h = maxV > 0 ? (values[i] / maxV) * 88 : 0.0;
        return pw.Expanded(
          child: pw.Column(
            mainAxisAlignment: pw.MainAxisAlignment.end,
            children: [
              pw.Text(values[i].round().toString(),
                  style: const pw.TextStyle(fontSize: 6)),
              pw.SizedBox(height: 2),
              pw.Container(
                height: h,
                margin: const pw.EdgeInsets.symmetric(horizontal: 2),
                color: color,
              ),
              pw.SizedBox(height: 3),
              pw.Text(_months[i], style: const pw.TextStyle(fontSize: 7)),
            ],
          ),
        );
      }),
    ),
  );
}
