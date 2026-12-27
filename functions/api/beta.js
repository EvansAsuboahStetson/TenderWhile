export async function onRequest({request, env}) {
  const reply = (status, error) => Response.json({ok: status === 200, error}, {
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
  const setting = env.BETA_ENDPOINT?.trim();
  if (!setting) return reply(503, 'missing_configuration');
  const id = setting.match(/^(?:https:\/\/script\.google\.com\/macros\/(?:u\/\d+\/)?s\/)?(AKfy[\w-]{40,})(?:\/exec\/?(?:\?[^#]*)?)?$/)?.[1];
  if (!id) return reply(503, 'invalid_configuration');
  try {
    const result = await fetch('https://script.google.com/macros/s/' + id + '/exec', {
      method:'POST', body: JSON.stringify({email}), redirect:'follow', signal:AbortSignal.timeout(20000)
    });
    if (!result.ok) return reply(502, 'upstream_' + result.status);
    if (result.url && new URL(result.url).hostname === 'accounts.google.com') return reply(502, 'sign_in_required');
    if (!result.headers.get('content-type')?.includes('application/json')) return reply(502, 'unexpected_response');
    return (await result.json()).ok === true ? reply(200) : reply(503, 'not_accepted');
  } catch {
    return reply(502, 'connection_failed');
  }
}
