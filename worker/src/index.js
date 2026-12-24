// Cloudflare Worker: Autumn-G2 live API proxy + Even Hub Dashboard Widget data.
// api.autumn.ai only allows CORS from platform.autumn.ai, so the Even WebView
// cannot call it directly. No secrets live here: callers forward their own
// X-API-Key (proxy) or pass the saved widget key in the widget query string,
// and only the Autumn API paths below are proxied.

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

const JSON_HEADERS = {
  ...CORS,
  'Content-Type': 'application/json',
};

// Full-display sample matching the Active Task Snapshot mockup. defaultData in
// web/widget/manifest.json stays within the 32-byte initial-value budget; the
// worker sample is refreshed data (512-byte budget) and is returned when no
// API key is configured yet.
export const WIDGET_SAMPLE = {
  cardHeader: 'AUTUMN',
  cardTitle: 'Cascadia Graph Theory\nResearchers',
  cardCount: '16 results · complete',
  cardRules: '9 match · 6 unclear · 1 no',
  cardSection: 'TOP MATCHES',
  cardMatch1: '· Avery Chen\n· Jordan Ellis',
  cardMatch2: '· Morgan Patel\n+13 more',
  expHeader: 'AUTUMN · ACTIVE TASK',
  expTitle: 'Cascadia Graph Theory Researchers',
  expCount: '16 results · complete',
  expRules: '9 match · 6 unclear · 1 not match',
  expDivider: '─'.repeat(40),
  expSection: 'TOP MATCHES',
  expMatches:
    '· Avery Chen — Cascadia National Lab\n' +
    '· Jordan Ellis — Harborlight Institute\n' +
    '· Morgan Patel — Northwind Computing\n' +
    '+13 more results',
};

function jsonResponse(data, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: JSON_HEADERS,
  });
}

function cleanText(value) {
  return String(value ?? '')
    .replace(/\s+/g, ' ')
    .trim();
}

function cellText(raw) {
  if (raw == null) return '';
  if (Array.isArray(raw)) {
    return raw.map(cellText).filter(Boolean).join(', ');
  }
  if (typeof raw === 'object') {
    if ('value' in raw) return cellText(raw.value);
    return '';
  }
  return cleanText(raw);
}

function truncateText(value, maxChars) {
  const chars = Array.from(cleanText(value));
  if (chars.length <= maxChars) return chars.join('');
  if (maxChars <= 3) return chars.slice(0, maxChars).join('');
  return `${chars.slice(0, maxChars - 3).join('')}...`;
}

function wrapText(value, maxChars, maxLines) {
  const words = cleanText(value).split(' ').filter(Boolean);
  if (!words.length) return [];
  const lines = [];
  let current = '';
  for (const word of words) {
    const candidate = current ? `${current} ${word}` : word;
    if (Array.from(candidate).length <= maxChars) {
      current = candidate;
      continue;
    }
    if (current) {
      lines.push(current);
      if (lines.length >= maxLines) return lines;
    }
    current = truncateText(word, maxChars);
  }
  if (current && lines.length < maxLines) lines.push(current);
  return lines;
}

function firstNumber(...values) {
  for (const value of values) {
    if (typeof value === 'number' && Number.isFinite(value)) return Math.trunc(value);
    if (typeof value === 'string') {
      const parsed = Number.parseInt(value, 10);
      if (Number.isFinite(parsed)) return parsed;
    }
  }
  return 0;
}

function rowRuleFields(row) {
  const fields = [];
  for (const [key, raw] of Object.entries(row || {})) {
    if (key.startsWith('_')) continue;
    const lower = key.toLowerCase();
    if (lower.startsWith('rule_') || lower === 'rule' || lower.includes('rule')) {
      fields.push(cellText(raw).toLowerCase());
    }
  }
  return fields;
}

function classifyRule(value) {
  if (['not match', 'mismatch', 'no', 'false', 'fail', 'failed'].includes(value)) {
    return 'notMatch';
  }
  if (['match', 'yes', 'true', 'pass', 'passed'].includes(value)) return 'match';
  if (['unclear', 'unsure', '?', 'unknown', 'partial'].includes(value)) {
    return 'unclear';
  }
  return null;
}

function countRules(rows) {
  const counts = { match: 0, unclear: 0, notMatch: 0, total: 0 };
  for (const row of rows) {
    for (const value of rowRuleFields(row)) {
      const kind = classifyRule(value);
      if (!kind) continue;
      counts[kind] += 1;
      counts.total += 1;
    }
  }
  return counts;
}

function formatRules(counts) {
  if (!counts.total) return 'No rule checks';
  const parts = [];
  if (counts.match) parts.push(`${counts.match} match`);
  if (counts.unclear) parts.push(`${counts.unclear} unclear`);
  if (counts.notMatch) parts.push(`${counts.notMatch} no`);
  return parts.join(' · ') || 'No rule checks';
}

function isAllMatch(row) {
  const rules = rowRuleFields(row);
  return rules.length > 0 && rules.every((value) => classifyRule(value) === 'match');
}

function rowTitle(row) {
  const preferred = ['name', 'title', 'company', 'person', 'headline', 'full_name'];
  for (const key of preferred) {
    for (const [field, raw] of Object.entries(row || {})) {
      if (field.toLowerCase() !== key) continue;
      const value = cellText(raw);
      if (value) return value;
    }
  }
  for (const [field, raw] of Object.entries(row || {})) {
    if (field.startsWith('_') || field.toLowerCase().includes('rule')) continue;
    const value = cellText(raw);
    if (value) return value;
  }
  return '';
}

function rowOrg(row, title) {
  const preferred = [
    'institution',
    'organization',
    'company',
    'affiliation',
    'employer',
    'phd_institution',
    'location',
    'region',
    'city',
  ];
  for (const key of preferred) {
    for (const [field, raw] of Object.entries(row || {})) {
      if (field.toLowerCase() !== key) continue;
      const value = cellText(raw);
      if (value && value.toLowerCase() !== title.toLowerCase()) return value;
    }
  }
  return '';
}

function statusLabel(task, chosen) {
  const raw = cleanText(
    task.state || task.status || chosen.state || chosen.status || '',
  ).toLowerCase();
  const done = task.done === true || chosen.done === true;
  if (
    done ||
    ['complete', 'completed', 'done', 'success', 'succeeded'].includes(raw)
  ) {
    return 'complete';
  }
  if (['failed', 'error'].includes(raw)) return 'failed';
  if (['canceled', 'cancelled'].includes(raw)) return 'canceled';
  if (raw) return raw;
  return 'working';
}

function selectTopRows(rows) {
  const indexed = rows.map((row, index) => ({ row, index }));
  indexed.sort((a, b) => {
    const am = isAllMatch(a.row) ? 0 : 1;
    const bm = isAllMatch(b.row) ? 0 : 1;
    return am - bm || a.index - b.index;
  });
  return indexed.map((entry) => entry.row);
}

function buildWidgetPayload(task, chosen, output) {
  const rows = Array.isArray(output?.rows) ? output.rows : [];
  const title =
    cleanText(task.name || chosen.name || task.title || chosen.title) ||
    'Autumn task';
  const state = statusLabel(task, chosen);
  const rowCount = firstNumber(
    task.output_count,
    task.row_count,
    task.progress?.rows,
    task.rows,
    chosen.output_count,
    chosen.row_count,
    chosen.progress?.rows,
    chosen.rows,
    rows.length,
  );
  const counts = countRules(rows);
  const rules = formatRules(counts);
  const ordered = selectTopRows(rows);
  const entries = ordered
    .map((row) => {
      const name = rowTitle(row);
      return { name, org: rowOrg(row, name) };
    })
    .filter((entry) => entry.name);

  const cardTitle = wrapText(title, 26, 2).join('\n');
  const cardCount = `${rowCount} ${rowCount === 1 ? 'result' : 'results'} · ${state}`;
  const cardNames = entries.slice(0, 3).map((entry) => truncateText(entry.name, 24));
  const shown = cardNames.length;
  const remaining = Math.max(0, rowCount - shown);
  const cardMatch1 =
    cardNames
      .slice(0, 2)
      .map((name) => `· ${name}`)
      .join('\n') || 'No entries yet';
  const cardMatch2 =
    [
      cardNames[2] ? `· ${cardNames[2]}` : '',
      remaining > 0 ? `+${remaining} more` : '',
    ]
      .filter(Boolean)
      .join('\n');

  const expLines = entries.slice(0, 3).map((entry) => {
    const label = entry.org ? `${entry.name} — ${entry.org}` : entry.name;
    return `· ${truncateText(label, 42)}`;
  });
  const expRemaining = Math.max(0, rowCount - Math.min(entries.length, 3));
  if (expRemaining > 0) expLines.push(`+${expRemaining} more results`);
  if (!expLines.length) expLines.push('No entries yet');

  return {
    cardHeader: 'AUTUMN',
    cardTitle,
    cardCount,
    cardRules: truncateText(rules, 26),
    cardSection: 'TOP MATCHES',
    cardMatch1,
    cardMatch2,
    expHeader: 'AUTUMN · ACTIVE TASK',
    expTitle: truncateText(title, 44),
    expCount: truncateText(cardCount, 44),
    expRules: truncateText(rules, 44),
    expDivider: '─'.repeat(40),
    expSection: 'TOP MATCHES',
    expMatches: expLines.slice(0, 4).join('\n'),
  };
}

async function fetchAutumnJson(path, key) {
  const response = await fetch(new URL(path, UPSTREAM), {
    headers: {
      'X-API-Key': key,
      Accept: 'application/json',
      'User-Agent': 'Autumn-G2-Widget/0.1',
    },
  });
  if (!response.ok) {
    throw new Error(`Autumn API ${response.status}`);
  }
  return response.json();
}

async function handleWidget(request, url) {
  if (request.method === 'OPTIONS') {
    return new Response(null, { status: 204, headers: CORS });
  }
  if (request.method !== 'GET') {
    return jsonResponse({ error: 'method_not_allowed' }, 405);
  }
  const key = cleanText(url.searchParams.get('key'));
  if (!key) return jsonResponse(WIDGET_SAMPLE);
  try {
    const tasks = await fetchAutumnJson('/task?limit=10', key);
    if (!Array.isArray(tasks) || !tasks.length) return jsonResponse(WIDGET_SAMPLE);
    const withId = tasks.filter((task) => task && task.task_id);
    if (!withId.length) return jsonResponse(WIDGET_SAMPLE);
    const chosen =
      withId.find((task) => {
        const state = cleanText(task.state || task.status).toLowerCase();
        return task.done !== true && !['completed', 'complete', 'failed', 'canceled', 'cancelled'].includes(state);
      }) || withId[0];
    const id = encodeURIComponent(chosen.task_id);
    const [detail, output] = await Promise.all([
      fetchAutumnJson(`/task/${id}?wait=0`, key).catch(() => null),
      fetchAutumnJson(`/task/${id}/output?limit=100`, key).catch(() => null),
    ]);
    return jsonResponse(buildWidgetPayload(detail || chosen, chosen, output));
  } catch (_error) {
    return jsonResponse({ error: 'widget_upstream_error' }, 502);
  }
}

export default {
  async fetch(request) {
    const url = new URL(request.url);
    if (url.pathname === '/widget') {
      return handleWidget(request, url);
    }
    if (request.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: CORS });
    }
    if (!ALLOWED_METHODS.has(request.method)) {
      return new Response(JSON.stringify({ error: 'method_not_allowed' }), {
        status: 405,
        headers: JSON_HEADERS,
      });
    }
    if (!ALLOWED_PATH.test(url.pathname)) {
      return new Response(JSON.stringify({ error: 'not_found' }), {
        status: 404,
        headers: JSON_HEADERS,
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
          headers: JSON_HEADERS,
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
