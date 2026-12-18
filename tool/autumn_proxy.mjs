import http from 'node:http';

const PORT = Number(process.env.AUTUMN_PROXY_PORT || 8787);
const TARGET = process.env.AUTUMN_API_TARGET || 'https://api.autumn.ai';
const ALLOWED_PATHS = /^\/(task|tasks|upload|credits)(\/|$|\?)/;

function corsHeaders(origin) {
  return {
    'Access-Control-Allow-Origin': origin || '*',
    'Access-Control-Allow-Headers': 'X-API-Key, Content-Type',
    'Access-Control-Allow-Methods': 'DELETE, GET, HEAD, OPTIONS, PATCH, POST, PUT',
    'Access-Control-Expose-Headers': 'X-Next-Cursor, Retry-After',
    Vary: 'Origin',
  };
}

const server = http.createServer(async (req, res) => {
  const cors = corsHeaders(req.headers.origin);
  if (req.method === 'OPTIONS') {
    res.writeHead(204, cors);
    res.end();
    return;
  }
  if (!req.url || !ALLOWED_PATHS.test(req.url)) {
    res.writeHead(404, { ...cors, 'Content-Type': 'application/json' });
    res.end(JSON.stringify({ error: 'not_found', message: 'Unsupported proxy path.' }));
    return;
  }

  const headers = {};
  for (const key of ['x-api-key', 'content-type', 'accept']) {
    if (req.headers[key]) headers[key] = req.headers[key];
  }
  const chunks = [];
  for await (const chunk of req) chunks.push(chunk);
  const body = chunks.length ? Buffer.concat(chunks) : undefined;

  try {
    const upstream = await fetch(new URL(req.url, TARGET), {
      method: req.method,
      headers,
      body: req.method === 'GET' || req.method === 'HEAD' ? undefined : body,
    });
    res.writeHead(upstream.status, {
      ...cors,
      'Content-Type': upstream.headers.get('content-type') || 'application/json',
    });
    res.end(Buffer.from(await upstream.arrayBuffer()));
  } catch (error) {
    res.writeHead(502, { ...cors, 'Content-Type': 'application/json' });
    res.end(JSON.stringify({ error: 'proxy_error', message: String(error) }));
  }
});

server.listen(PORT, '127.0.0.1', () => {
  console.log(`Autumn dev proxy listening on http://127.0.0.1:${PORT} -> ${TARGET}`);
});
