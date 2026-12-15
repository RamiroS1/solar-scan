import { createClient } from 'jsr:@supabase/supabase-js@2';
import { corsHeaders, json } from '../_shared/http.ts';

const MAX_PNG_BYTES = 200 * 1024;

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }
  try {
    const url = new URL(req.url);
    const token = url.searchParams.get('t')?.trim();
    if (!token) {
      if (req.method === 'GET' && url.searchParams.get('format') !== 'json') {
        return htmlPage('Falta el link', '<p>Este enlace no es valido.</p>', 400);
      }
      return json({ error: 'Falta el token' }, 400);
    }

    const db = createClient(
      Deno.env.get('SUPABASE_URL') ?? '',
      Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '',
      { auth: { persistSession: false } },
    );

    if (req.method === 'POST') {
      return await signShare(db, token, req);
    }
    if (req.method !== 'GET') {
      return json({ error: 'Metodo no permitido' }, 405);
    }

    const { data, error } = await db
      .from('proposal_shares')
      .select('payload,status,signer_name,signed_at,signature_png')
      .eq('token', token)
      .maybeSingle();
    if (error) return json({ error: error.message }, 500);
    if (!data?.payload) {
      if (url.searchParams.get('format') === 'json') {
        return json({ error: 'No encontrada' }, 404);
      }
      return htmlPage(
        'Propuesta no encontrada',
        '<p>Este enlace no existe o ya no esta disponible.</p>',
        404,
      );
    }

    if (url.searchParams.get('format') === 'json') {
      return json({
        status: data.status ?? 'sent',
        signerName: data.signer_name,
        signedAt: data.signed_at,
        signaturePng: data.signature_png,
        payload: data.payload,
      });
    }

    const body = render(data.payload) +
      signatureSection({
        status: String(data.status ?? 'sent'),
        signerName: data.signer_name as string | null,
        signedAt: data.signed_at as string | null,
        signaturePng: data.signature_png as string | null,
        token,
      });
    return htmlPage('Propuesta SolarScan', body, 200);
  } catch (error) {
    return json(
      { error: error instanceof Error ? error.message : String(error) },
      500,
    );
  }
});

async function signShare(
  db: ReturnType<typeof createClient>,
  token: string,
  req: Request,
): Promise<Response> {
  const body = await req.json().catch(() => null);
  const row = asObject(body);
  const signerName = String(row.signerName ?? '').trim();
  const signaturePng = String(row.signaturePng ?? '').trim();
  if (!signerName) return json({ error: 'Escribe el nombre de quien firma.' }, 400);
  if (!signaturePng) return json({ error: 'Falta la firma.' }, 400);

  let bytes: Uint8Array;
  try {
    const cleaned = signaturePng.includes(',')
      ? signaturePng.split(',').pop() ?? ''
      : signaturePng;
    bytes = Uint8Array.from(atob(cleaned), (c) => c.charCodeAt(0));
  } catch {
    return json({ error: 'La firma no es una imagen valida.' }, 400);
  }
  if (bytes.length === 0) return json({ error: 'Falta la firma.' }, 400);
  if (bytes.length > MAX_PNG_BYTES) {
    return json({ error: 'La firma es demasiado grande.' }, 400);
  }

  const existing = await db
    .from('proposal_shares')
    .select('status')
    .eq('token', token)
    .maybeSingle();
  if (existing.error) return json({ error: existing.error.message }, 500);
  if (!existing.data) return json({ error: 'No encontrada' }, 404);
  if (existing.data.status === 'approved') {
    return json({ error: 'Esta propuesta ya fue firmada.' }, 409);
  }

  const signedAt = new Date().toISOString();
  const cleaned = signaturePng.includes(',')
    ? signaturePng.split(',').pop() ?? signaturePng
    : signaturePng;
  const updated = await db
    .from('proposal_shares')
    .update({
      status: 'approved',
      signer_name: signerName,
      signed_at: signedAt,
      signature_png: cleaned,
    })
    .eq('token', token)
    .eq('status', 'sent')
    .select('status,signer_name,signed_at')
    .maybeSingle();
  if (updated.error) return json({ error: updated.error.message }, 500);
  if (!updated.data) return json({ error: 'Esta propuesta ya fue firmada.' }, 409);
  return json({
    status: 'approved',
    signerName: updated.data.signer_name,
    signedAt: updated.data.signed_at,
  });
}

function signatureSection(args: {
  status: string;
  signerName: string | null;
  signedAt: string | null;
  signaturePng: string | null;
  token: string;
}): string {
  if (args.status === 'approved' && args.signaturePng && args.signerName) {
    const when = args.signedAt
      ? new Date(args.signedAt).toISOString().replace('T', ' ').replace(/\.\d+Z$/, ' UTC')
      : '';
    return `
    <section>
      <h2>Aceptacion</h2>
      <p class="ok">APROBADO</p>
      <p class="muted">Firmado por ${esc(args.signerName)} · ${esc(when)}</p>
      <img class="sign-img" alt="Firma" src="data:image/png;base64,${esc(args.signaturePng)}" />
    </section>`;
  }

  return `
  <section>
    <h2>Aceptacion</h2>
    <p class="muted">Firma para marcar esta propuesta como APROBADO.</p>
    <label class="field">Nombre
      <input id="signer" type="text" maxlength="120" autocomplete="name" placeholder="Tu nombre" />
    </label>
    <canvas id="pad" width="640" height="220" aria-label="Canvas de firma"></canvas>
    <div class="actions">
      <button type="button" id="clear" class="ghost">Borrar</button>
      <button type="button" id="sign" class="primary">Firmar y aceptar</button>
    </div>
    <p id="msg" class="muted"></p>
  </section>
  <script>
    (function () {
      var token = ${JSON.stringify(args.token)};
      var canvas = document.getElementById('pad');
      var ctx = canvas.getContext('2d');
      var drawing = false;
      var dirty = false;
      function pos(e) {
        var r = canvas.getBoundingClientRect();
        var src = e.touches && e.touches[0] ? e.touches[0] : e;
        return {
          x: (src.clientX - r.left) * (canvas.width / r.width),
          y: (src.clientY - r.top) * (canvas.height / r.height)
        };
      }
      function start(e) {
        e.preventDefault();
        drawing = true;
        var p = pos(e);
        ctx.beginPath();
        ctx.moveTo(p.x, p.y);
      }
      function move(e) {
        if (!drawing) return;
        e.preventDefault();
        var p = pos(e);
        ctx.lineWidth = 2.4;
        ctx.lineCap = 'round';
        ctx.strokeStyle = '#102033';
        ctx.lineTo(p.x, p.y);
        ctx.stroke();
        dirty = true;
      }
      function end() { drawing = false; }
      canvas.addEventListener('mousedown', start);
      canvas.addEventListener('mousemove', move);
      canvas.addEventListener('mouseup', end);
      canvas.addEventListener('mouseleave', end);
      canvas.addEventListener('touchstart', start, { passive: false });
      canvas.addEventListener('touchmove', move, { passive: false });
      canvas.addEventListener('touchend', end);
      document.getElementById('clear').onclick = function () {
        ctx.clearRect(0, 0, canvas.width, canvas.height);
        dirty = false;
      };
      document.getElementById('sign').onclick = async function () {
        var msg = document.getElementById('msg');
        var name = (document.getElementById('signer').value || '').trim();
        if (!name) { msg.textContent = 'Escribe el nombre de quien firma.'; return; }
        if (!dirty) { msg.textContent = 'Dibuja la firma en el recuadro.'; return; }
        msg.textContent = 'Enviando...';
        try {
          var res = await fetch(location.pathname + '?t=' + encodeURIComponent(token), {
            method: 'POST',
            headers: { 'Content-Type': 'application/json', 'Accept': 'application/json' },
            body: JSON.stringify({
              signerName: name,
              signaturePng: canvas.toDataURL('image/png')
            })
          });
          var data = await res.json().catch(function () { return {}; });
          if (!res.ok) {
            msg.textContent = data.error || 'No se pudo firmar.';
            return;
          }
          location.reload();
        } catch (err) {
          msg.textContent = 'No se pudo firmar.';
        }
      };
    })();
  </script>`;
}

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
  <p class="foot">Estimacion informativa. La firma electronica registra aceptacion de esta cotizacion.</p>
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
    :root { color-scheme: light; --ink:#102033; --muted:#5b6b7c; --line:#d7dee7; --card:#fff; --accent:#1f6feb; --ok:#0f7b4a; }
    * { box-sizing: border-box; }
    body { margin:0; font-family: ui-sans-serif, system-ui, -apple-system, Segoe UI, Roboto, sans-serif; background:linear-gradient(180deg,#eaf1fa,#f7f9fc 40%,#f7f9fc); color:var(--ink); }
    main { max-width: 720px; margin: 0 auto; padding: 24px 16px 48px; }
    header { margin-bottom: 20px; }
    .eyebrow { text-transform: uppercase; letter-spacing: .12em; font-size: 12px; color: var(--accent); margin: 0 0 8px; font-weight: 700; }
    h1 { margin: 0 0 6px; font-size: clamp(1.6rem, 4vw, 2.1rem); line-height: 1.15; }
    h2 { margin: 0 0 12px; font-size: 1rem; letter-spacing: .04em; text-transform: uppercase; color: var(--muted); }
    .muted { color: var(--muted); margin: 0 0 12px; }
    .pill { display:inline-block; margin:0; padding:6px 10px; border-radius:999px; background:#e7f0ff; color:var(--accent); font-size:13px; font-weight:600; }
    .ok { color: var(--ok); font-weight: 800; margin: 0 0 8px; }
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
    .field { display:block; margin: 0 0 10px; font-size: 13px; color: var(--muted); }
    .field input { display:block; width:100%; margin-top:6px; padding:12px; border:1px solid var(--line); border-radius:12px; font-size:16px; }
    #pad { width:100%; height:auto; touch-action:none; border:1px dashed var(--line); border-radius:12px; background:#fbfcfe; }
    .actions { display:flex; gap:10px; margin-top:12px; }
    button { border:0; border-radius:12px; padding:12px 14px; font-weight:700; font-size:14px; }
    .primary { background: var(--accent); color:#fff; flex:1; }
    .ghost { background:#eef3f8; color:var(--ink); }
    .sign-img { width:100%; max-width:420px; background:#fff; border:1px solid var(--line); border-radius:12px; }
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
