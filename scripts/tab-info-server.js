// tab-info-server.js
// Le as abas abertas do navegador (Brave) via Chrome DevTools Protocol (CDP)
// e expoe URL + titulo em JSON para o widget do Zebar.
//
// O navegador precisa estar rodando com a depuracao remota ativa:
//   brave.exe --remote-debugging-port=9222
//
// Endpoints:
//   GET /tabs      -> [ { id, url, title, domain } , ... ]   (paginas normais)
//   GET /health    -> { ok: true }

const http = require('http');
const path = require('path');
const fs = require('fs');

const PORT = 6128;
const CDP_URL = 'http://127.0.0.1:9222/json';
const POLL_INTERVAL_MS = 1000;
const LOG_FILE = path.join(__dirname, 'tab-info-server.log');

let cache = [];
let lastUpdated = 0;

function log(msg) {
  const ts = new Date().toISOString();
  try {
    fs.appendFileSync(LOG_FILE, `[${ts}] ${msg}\n`);
  } catch (e) {}
}

function toDomain(url) {
  try {
    return new URL(url).hostname.replace(/^www\./, '');
  } catch (e) {
    return '';
  }
}

function refresh() {
  http
    .get(CDP_URL, (res) => {
      let body = '';
      res.on('data', (c) => (body += c));
      res.on('end', () => {
        try {
          const all = JSON.parse(body);
          const pages = (all || [])
            .filter((t) => t && t.type === 'page')
            .map((t) => ({
              id: t.id,
              url: t.url || '',
              title: t.title || '',
              domain: toDomain(t.url),
            }));
          cache = pages;
          lastUpdated = Date.now();
        } catch (e) {
          log('falha ao parsear tabs: ' + e.message);
        }
      });
    })
    .on('error', (e) => {
      // Navegador sem depuracao remota ou fechado. Mantem cache anterior.
    });
}

refresh();
setInterval(refresh, POLL_INTERVAL_MS);

http
  .createServer((req, res) => {
    res.setHeader('Access-Control-Allow-Origin', '*');
    res.setHeader('Cache-Control', 'no-store, no-cache, must-revalidate');
    res.setHeader('Content-Type', 'application/json');

    if (req.url && req.url.includes('health')) {
      res.end(JSON.stringify({ ok: true }));
      return;
    }

    res.end(JSON.stringify({ tabs: cache, lastUpdated }));
  })
  .listen(PORT, 'localhost', () => {
    log(`ouvindo em http://localhost:${PORT}/tabs (CDP: ${CDP_URL})`);
  });
