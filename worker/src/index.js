// Cloudflare Worker CORS proxy for Autumn-G2 live mode.
// api.autumn.ai only allows CORS from platform.autumn.ai, so the Even WebView
// cannot call it directly. No secrets live here: the callers' X-API-Key header
// is forwarded unchanged, and only the Autumn API paths below are proxied.

const UPSTREAM = 'https://api.autumn.ai';
const ALLOWED_PATH = /^\/(task|tasks|upload|credits)(\/|$)/;
const ALLOWED_METHODS = new Set(['GET', 'POST', 'PUT', 'DELETE']);

const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'X-API-Key, Content-Type, Accept',
  'Access-Control-Allow-Methods': 'GET, POST, PUT, DELETE, OPTIONS',
  'Access-Control-Expose-Headers': 'Retry-After, X-Next-Cursor',
  'Access-Control-Max-Age': '600',
  Vary: 'Origin',
};

export default {
  async fetch(request) {
    const url = new URL(request.url);
    if (request.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: CORS });
    }
    if (!ALLOWED_METHODS.has(request.method)) {
      return new Response(JSON.stringify({ error: 'method_not_allowed' }), {
        status: 405,
        headers: { ...CORS, 'Content-Type': 'application/json' },
      });
    }
    if (!ALLOWED_PATH.test(url.pathname)) {
      return new Response(JSON.stringify({ error: 'not_found' }), {
        status: 404,
        headers: { ...CORS, 'Content-Type': 'application/json' },
      });
    }

    const target = new URL(url.pathname + url.search, UPSTREAM);
    const headers = new Headers();
    for (const name of ['x-api-key', 'content-type', 'accept']) {
      const value = request.headers.get(name);
      if (value) headers.set(name, value);
    }
    headers.set('user-agent', 'Autumn-G2/0.1');

    let upstream;
    try {
      upstream = await fetch(target, {
        method: request.method,
        headers,
        body: request.method === 'GET' ? undefined : request.body,
      });
    } catch (error) {
      return new Response(
        JSON.stringify({ error: 'proxy_error', message: String(error) }),
        {
          status: 502,
          headers: { ...CORS, 'Content-Type': 'application/json' },
        },
      );
    }

    const responseHeaders = new Headers(upstream.headers);
    for (const [key, value] of Object.entries(CORS)) {
      responseHeaders.set(key, value);
    }
    return new Response(upstream.body, {
      status: upstream.status,
      statusText: upstream.statusText,
      headers: responseHeaders,
    });
  },
};
