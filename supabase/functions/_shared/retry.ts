/** Reintenta solo 429 y 529, que es lo que pide PVGIS. */
export async function fetchWithRetry(
  url: string,
  init: RequestInit = {},
  attempts = 4,
): Promise<Response> {
  let waitMs = 1000;
  for (let attempt = 0; attempt < attempts; attempt++) {
    const response = await fetch(url, init);
    if (response.status !== 429 && response.status !== 529) return response;
    if (attempt === attempts - 1) return response;
    const retryAfter = Number(response.headers.get('retry-after'));
    const delay =
      Number.isFinite(retryAfter) && retryAfter > 0 ? retryAfter * 1000 : waitMs;
    await new Promise((resolve) => setTimeout(resolve, delay));
    waitMs *= 2;
  }
  throw new Error('sin respuesta');
}
