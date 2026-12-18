import '../models.dart';

/// Aplica knobs comerciales sobre el proyecto sin mutar el layout.
class ProposalVariants {
  /// Basico ~70 % de los modulos, Estandar el layout, Premium con bateria.
  static List<ProposalVariant> defaultsFor(Project project) {
    final n = project.panels.length;
    final basic = n <= 1 ? n : (n * 0.7).ceil().clamp(1, n);
    return [
      ProposalVariant(
        id: 'basico',
        name: 'Basico',
        panelCount: basic,
        includeBattery: false,
      ),
      ProposalVariant(
        id: 'estandar',
        name: 'Estandar',
        panelCount: n,
        includeBattery: false,
      ),
      ProposalVariant(
        id: 'premium',
        name: 'Premium',
        panelCount: n,
        includeBattery: true,
      ),
    ];
  }

  /// Rellena Basico / Estandar / Premium la primera vez. True si cambio.
  static bool ensureDefaults(Project project) {
    if (project.variants.isNotEmpty || project.panels.isEmpty) return false;
    project.variants.addAll(defaultsFor(project));
    project.selectedVariantId ??= project.variants.first.id;
    return true;
  }

  static ProposalVariant? selectedOf(Project project) {
    final id = project.selectedVariantId;
    if (id == null || project.variants.isEmpty) return null;
    for (final variant in project.variants) {
      if (variant.id == id) return variant;
    }
    return project.variants.first;
  }

  /// Proyecto de calculo para la variante activa, o el original si no hay.
  static Project selectedProject(Project project) {
    final variant = selectedOf(project);
    if (variant == null) return project;
    return apply(project, variant);
  }

  /// Copia de calculo. No muta [base].
  static Project apply(Project base, ProposalVariant variant) {
    final count = variant.panelCount.clamp(0, base.panels.length);
    final module = _module(base, variant.moduleId);
    final finance = FinancialInputs(
      costPerWp: variant.costPerWp ?? base.finance.costPerWp,
      tariffPerKwh: base.finance.tariffPerKwh,
      escalation: base.finance.escalation,
      discountRate: base.finance.discountRate,
      degradation: base.finance.degradation,
      selfConsumption: base.finance.selfConsumption,
      horizonYears: base.finance.horizonYears,
      currency: base.finance.currency,
      loanTermMonths: base.finance.loanTermMonths,
      loanAnnualRate: base.finance.loanAnnualRate,
    );
    return Project(
      id: base.id,
      customer: base.customer,
      address: base.address,
      phone: base.phone,
      latitude: base.latitude,
      longitude: base.longitude,
      facets: base.facets,
      panels: base.panels.take(count).toList(),
      module: module,
      annualConsumptionKwh: base.annualConsumptionKwh,
      consumptionMode: base.consumptionMode,
      loads: base.loads,
      simultaneity: base.simultaneity,
      panelCap: count,
      losses: base.losses,
      dcAcMin: base.dcAcMin,
      dcAcMax: base.dcAcMax,
      status: base.status,
      finance: finance,
      createdAt: base.createdAt,
      archetypeIndex: base.archetypeIndex,
      targetAreaM2: base.targetAreaM2,
      drawMode: base.drawMode,
      system: SystemConfiguration(
        includeBattery: variant.includeBattery,
        batteryId: base.system.batteryId,
        inverterId: base.system.inverterId,
        inverterSnapshot: base.system.inverterSnapshot,
        designMinC: base.system.designMinC,
        designMaxC: base.system.designMaxC,
        pricing: base.system.pricing,
      ),
      solarSite: base.solarSite,
      variants: base.variants,
      selectedVariantId: variant.id,
      gridType: base.gridType,
      shareToken: base.shareToken,
    );
  }
}

PanelModule _module(Project base, String? moduleId) {
  if (moduleId == null) return base.module;
  for (final item in PanelCatalog.items) {
    if (item.id == moduleId) return item;
  }
  if (moduleId == PanelModule.trina450.id) return PanelModule.trina450;
  return base.module;
}
