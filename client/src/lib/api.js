// All calls go through the web app's /bff proxy (cookie session + antiforgery header); the browser holds no API token.
const csrf = () => document.querySelector('meta[name="csrf-token"]')?.content ?? '';

function toLogin() {
  window.location.href = '/Account/Login?returnUrl=' + encodeURIComponent(window.location.pathname + window.location.search);
}

async function call(method, path, body, isForm = false) {
  const opts = { method, credentials: 'same-origin', headers: { Accept: 'application/json', 'X-CSRF-TOKEN': csrf() } };
  if (body !== undefined) {
    if (isForm) opts.body = body;
    else {
      opts.headers['Content-Type'] = 'application/json';
      opts.body = JSON.stringify(body);
    }
  }
  let res;
  try {
    res = await fetch('/bff/' + path.replace(/^\//, ''), opts);
  } catch {
    return { success: false, message: 'The server could not be reached. Check your connection and try again.' };
  }
  if (res.status === 401) {
    toLogin();
    return { success: false, message: 'Your session has ended.' };
  }
  let json;
  try {
    json = await res.json();
  } catch {
    json = { success: false, message: `The server answered ${res.status}.` };
  }
  if (!res.ok && json.success !== false) json = { success: false, message: json.message || `The server answered ${res.status}.` };
  return json;
}

export function query(params) {
  const q = new URLSearchParams();
  Object.entries(params || {}).forEach(([k, v]) => {
    if (v !== undefined && v !== null && v !== '') q.append(k, v);
  });
  const s = q.toString();
  return s ? '?' + s : '';
}

export const api = {
  get: (path, params) => call('GET', path + query(params)),
  post: (path, body) => call('POST', path, body ?? {}),
  upload: (path, formData) => call('POST', path, formData, true),
  fileUrl: (path) => '/bff/' + path.replace(/^\//, '')
};

/** Page URLs carry an encrypted ?q= token, so they come from the server. */
export async function pageLink(target, id, tab) {
  const res = await fetch('/app/link', {
    method: 'POST',
    credentials: 'same-origin',
    headers: { 'Content-Type': 'application/json', 'X-CSRF-TOKEN': csrf() },
    body: JSON.stringify({ target, id, tab })
  });
  if (res.status === 401) { toLogin(); return null; }
  if (!res.ok) return null;
  return (await res.json()).url;
}

export async function go(target, id, tab) {
  const url = await pageLink(target, id, tab);
  if (url) window.location.href = url;
}

/** Empty strings become null so the API binds optional numbers and dates. */
export function clean(obj) {
  const out = {};
  Object.entries(obj).forEach(([k, v]) => { out[k] = v === '' ? null : v; });
  return out;
}
