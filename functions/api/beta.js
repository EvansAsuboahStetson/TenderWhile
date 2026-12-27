export async function onRequest({request, env}) {
  const reply = status => Response.json({ok: status === 200}, {
    status, headers: {'Cache-Control': 'no-store'}
  });
  if (request.method !== 'POST') return reply(405);
  if (request.headers.get('Origin') !== new URL(request.url).origin) return reply(403);
  if (!request.headers.get('Content-Type')?.startsWith('application/x-www-form-urlencoded')
      || Number(request.headers.get('Content-Length') || Infinity) > 1024) return reply(400);
  const form = new URLSearchParams(await request.text());
  if (form.get('company')) return reply(400);
  const email = (form.get('email') || '').trim().toLowerCase();
  if (email.length > 254 || !/^[a-z0-9][a-z0-9._%+'-]{0,63}@[a-z0-9-]+(?:\.[a-z0-9-]+)*\.[a-z]{2,63}$/.test(email)
      || email.includes('..') || email.includes('.@')) return reply(400);
  if (!/^https:\/\/script\.google\.com\/macros\/s\/[\w-]+\/exec$/.test(env.BETA_ENDPOINT)) return reply(503);
  try {
    const result = await fetch(env.BETA_ENDPOINT, {
      method:'POST', body: JSON.stringify({email}), signal:AbortSignal.timeout(20000)
    });
    return reply(result.ok && (await result.json()).ok === true ? 200 : 503);
  } catch {
    return reply(503);
  }
}
