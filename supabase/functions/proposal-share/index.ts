import { createClient } from 'jsr:@supabase/supabase-js@2';
import { corsHeaders, json } from '../_shared/http.ts';

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }
  try {
    if (req.method !== 'GET') {
      return json({ error: 'Solo GET' }, 405);
    }
    const token = new URL(req.url).searchParams.get('t')?.trim();
    if (!token) {
      return htmlPage('Falta el link', '<p>Este enlace no es valido.</p>', 400);
    }
    const db = createClient(
      Deno.env.get('SUPABASE_URL') ?? '',
      Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '',
      { auth: { persistSession: false } },
    );
    const { data, error } = await db
      .from('proposal_shares')
      .select('payload')
      .eq('token', token)
      .maybeSingle();
    if (error) return json({ error: error.message }, 500);
    if (!data?.payload) {
      return htmlPage(
        'Propuesta no encontrada',
        '<p>Este enlace no existe o ya no esta disponible.</p>',
        404,
      );
    }
    return htmlPage('Propuesta SolarScan', render(data.payload), 200);
  } catch (error) {
    return json(
      { error: error instanceof Error ? error.message : String(error) },
      500,
    );
  }
});

function render(raw: unknown): string {
  const p = asObject(raw);
  const currency = String(p.currency ?? 'COP ');
  const bom = asList(p.bom);
  const breakdown = asList(p.breakdown);
  const payback = Number(p.paybackYears);
  const paybackLabel = Number.isFinite(payback) && payback >= 0
    ? `${payback.toFixed(1)} anos`
    : 'n/d';

  return `
  <header>
    <p class="eyebrow">SolarScan</p>
    <h1>${esc(String(p.customer || 'Propuesta'))}</h1>
    <p class="muted">${esc(String(p.address || ''))}</p>
    <p class="pill">${esc(String(p.variantName || 'Propuesta'))}</p>
  </header>
  <section class="kpis">
    ${kpi(fmt(Number(p.kwp), 2), 'kWp')}
    ${kpi(String(Math.round(Number(p.annualKwh) || 0)), 'kWh/ano')}
    ${kpi(currency + money(Number(p.capex)), 'Inversion')}
    ${kpi(paybackLabel, 'Retorno')}
  </section>
  <section>
    <h2>Que incluye</h2>
    <ul class="bom">
      ${
    bom.map((line) => {
      const row = asObject(line);
      return `<li><strong>${esc(String(row.category || ''))}</strong>
        <span>${esc(String(row.description || ''))}</span>
        <em>${esc(String(row.quantity || ''))}</em></li>`;
    }).join('')
  }
    </ul>
  </section>
  <section>
    <h2>Inversion</h2>
    <ul class="bom">
      ${
    breakdown.map((line) => {
      const row = asObject(line);
      return `<li><strong>${esc(String(row.label || ''))}</strong>
        <em>${esc(currency + money(Number(row.amount)))}</em></li>`;
    }).join('')
  }
      <li class="total"><strong>Total</strong>
        <em>${esc(currency + money(Number(p.capex)))}</em></li>
    </ul>
  </section>
  <p class="foot">Estimacion informativa. No es un contrato. La produccion real puede variar.</p>
  `;
}

function kpi(value: string, label: string): string {
  return `<div class="kpi"><strong>${esc(value)}</strong><span>${
    esc(label)
  }</span></div>`;
}

function htmlPage(title: string, body: string, status: number): Response {
  const page = `<!doctype html>
<html lang="es">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>${esc(title)}</title>
  <style>
    :root { color-scheme: light; --ink:#102033; --muted:#5b6b7c; --line:#d7dee7; --bg:#f4f7fb; --card:#fff; --accent:#1f6feb; }
    * { box-sizing: border-box; }
    body { margin:0; font-family: ui-sans-serif, system-ui, -apple-system, Segoe UI, Roboto, sans-serif; background:linear-gradient(180deg,#eaf1fa,#f7f9fc 40%,#f7f9fc); color:var(--ink); }
    main { max-width: 720px; margin: 0 auto; padding: 24px 16px 48px; }
    header { margin-bottom: 20px; }
    .eyebrow { text-transform: uppercase; letter-spacing: .12em; font-size: 12px; color: var(--accent); margin: 0 0 8px; font-weight: 700; }
    h1 { margin: 0 0 6px; font-size: clamp(1.6rem, 4vw, 2.1rem); line-height: 1.15; }
    h2 { margin: 0 0 12px; font-size: 1rem; letter-spacing: .04em; text-transform: uppercase; color: var(--muted); }
    .muted { color: var(--muted); margin: 0 0 12px; }
    .pill { display:inline-block; margin:0; padding:6px 10px; border-radius:999px; background:#e7f0ff; color:var(--accent); font-size:13px; font-weight:600; }
    .kpis { display:grid; grid-template-columns: repeat(2, minmax(0,1fr)); gap:10px; margin: 18px 0 22px; }
    @media (min-width: 640px) { .kpis { grid-template-columns: repeat(4, minmax(0,1fr)); } }
    .kpi, section { background: var(--card); border: 1px solid var(--line); border-radius: 16px; }
    .kpi { padding: 14px; }
    .kpi strong { display:block; font-size: 1.15rem; }
    .kpi span { color: var(--muted); font-size: 12px; }
    section { padding: 16px; margin-bottom: 14px; }
    .bom { list-style:none; margin:0; padding:0; }
    .bom li { display:grid; grid-template-columns: 1fr auto; gap: 4px 12px; padding: 10px 0; border-bottom: 1px solid var(--line); font-size: 14px; }
    .bom li span { grid-column: 1 / -1; color: var(--muted); font-size: 13px; }
    .bom li.total { border-bottom:0; font-size: 15px; }
    .bom em { font-style: normal; font-weight: 600; }
    .foot { color: var(--muted); font-size: 12px; line-height: 1.45; margin: 8px 2px 0; }
  </style>
</head>
<body><main>${body}</main></body>
</html>`;
  return new Response(page, {
    status,
    headers: {
      ...corsHeaders,
      'Content-Type': 'text/html; charset=utf-8',
      'Cache-Control': 'no-store',
    },
  });
}

function money(value: number): string {
  const n = Math.round(Math.abs(value || 0)).toString();
  const parts = [];
  for (let i = n.length; i > 0; i -= 3) {
    parts.unshift(n.slice(Math.max(0, i - 3), i));
  }
  return (value < 0 ? '-' : '') + parts.join('.');
}

function fmt(value: number, digits: number): string {
  return Number.isFinite(value) ? value.toFixed(digits) : '0';
}

function asObject(value: unknown): Record<string, unknown> {
  return value && typeof value === 'object' && !Array.isArray(value)
    ? value as Record<string, unknown>
    : {};
}

function asList(value: unknown): unknown[] {
  return Array.isArray(value) ? value : [];
}

function esc(value: string): string {
  return value
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&#39;');
}
