// A small static server for app/build/web that sends the same headers as
// Cloudflare Pages will: it reads app/web/_headers (the copy in build/web).
//
//   node server.mjs [port] [--host 0.0.0.0]
//
// Used by the Playwright tests, and to preview the site from a phone on the
// same Wi-Fi (docs/web-preview.md). It serves files only; it has no other
// routes and logs nothing about the requests.
import { createServer } from 'node:http';
import { readFile, stat } from 'node:fs/promises';
import { existsSync, readFileSync } from 'node:fs';
import { extname, join, normalize, resolve, sep } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = fileURLToPath(new URL('.', import.meta.url));
export const root = resolve(here, '..', 'app', 'build', 'web');

const types = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.mjs': 'text/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.wasm': 'application/wasm',
  '.css': 'text/css; charset=utf-8',
  '.png': 'image/png',
  '.svg': 'image/svg+xml',
  '.ico': 'image/x-icon',
  '.otf': 'font/otf',
  '.ttf': 'font/ttf',
  '.woff2': 'font/woff2',
  '.txt': 'text/plain; charset=utf-8',
  '.md': 'text/markdown; charset=utf-8',
  '.bin': 'application/octet-stream',
  '.zip': 'application/zip',
  '.frag': 'application/octet-stream',
};

/** Parses the Cloudflare Pages `_headers` format: a path pattern line, then
 * indented `Name: value` lines, or `! Name` to detach a header. Only `/*` and
 * exact paths are used here. */
export function parseHeaders(text) {
  const rules = [];
  let current = null;
  for (const raw of text.split(/\r?\n/)) {
    if (!raw.trim() || raw.trim().startsWith('#')) continue;
    if (!/^\s/.test(raw)) {
      current = { pattern: raw.trim(), headers: {}, detached: [] };
      rules.push(current);
    } else if (current && raw.trim().startsWith('! ')) {
      current.detached.push(raw.trim().slice(2).trim());
    } else if (current) {
      const at = raw.indexOf(':');
      current.headers[raw.slice(0, at).trim()] = raw.slice(at + 1).trim();
    }
  }
  return rules;
}

function headersFor(rules, path) {
  const out = {};
  for (const rule of rules) {
    const p = rule.pattern;
    const matches = p === '/*' || p === path ||
      (p.endsWith('/*') && path.startsWith(p.slice(0, -1)));
    if (!matches) continue;
    Object.assign(out, rule.headers);
    for (const name of rule.detached) {
      for (const key of Object.keys(out)) {
        if (key.toLowerCase() === name.toLowerCase()) delete out[key];
      }
    }
  }
  return out;
}

export function startServer({ port = 0, host = '127.0.0.1' } = {}) {
  const headersFile = join(root, '_headers');
  if (!existsSync(join(root, 'index.html'))) {
    throw new Error(`${root} has no index.html: run "dart run tool/build_web.dart" first`);
  }
  const rules = existsSync(headersFile)
    ? parseHeaders(readFileSync(headersFile, 'utf8'))
    : [];
  const server = createServer(async (req, res) => {
    try {
      const url = new URL(req.url, 'http://localhost');
      let path = decodeURIComponent(url.pathname);
      if (path.endsWith('/')) path += 'index.html';
      const file = normalize(join(root, path));
      if (!file.startsWith(root + sep) || path.includes('/_headers')) {
        res.writeHead(404).end();
        return;
      }
      const info = await stat(file).catch(() => null);
      if (!info || !info.isFile()) {
        res.writeHead(404, headersFor(rules, path)).end();
        return;
      }
      const body = await readFile(file);
      res.writeHead(200, {
        'Content-Type': types[extname(file)] ?? 'application/octet-stream',
        'Cache-Control': 'no-cache',
        ...headersFor(rules, path),
      });
      res.end(req.method === 'HEAD' ? undefined : body);
    } catch {
      res.writeHead(500).end();
    }
  });
  return new Promise((done) => {
    server.listen(port, host, () => {
      const { port: actual } = server.address();
      done({ server, port: actual, origin: `http://${host === '0.0.0.0' ? 'localhost' : host}:${actual}` });
    });
  });
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const port = Number(process.argv[2] ?? 8080);
  const host = process.argv.includes('--host')
    ? process.argv[process.argv.indexOf('--host') + 1]
    : '127.0.0.1';
  const { port: actual } = await startServer({ port, host });
  console.log(`Serving ${root} on http://${host}:${actual}/ (Ctrl+C to stop)`);
}
