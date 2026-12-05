// monitor-server.js — ponte local entre o popup de monitor e o Windows.
// Porta 6129. Lê dados via monitor.ps1 e aplica resolução / tamanho de texto / HDR.
const http = require('http');
const path = require('path');
const fs = require('fs');
const { execFile } = require('child_process');

const PORT = 6129;
const PS1 = path.join(__dirname, 'monitor.ps1');
const LOG = path.join(__dirname, 'monitor-server.log');
const BAR_SIZE_FILE = path.join(__dirname, '..', 'generated', 'bar-text.json');
const DEFAULT_BAR_PX = 10;

let cachedInfo = null;
let cachedAt = 0;

function log(msg) {
  try {
    fs.appendFileSync(LOG, `${new Date().toISOString()} ${msg}\n`);
  } catch {}
}

function runPs(args) {
  return new Promise((resolve, reject) => {
    execFile(
      'powershell.exe',
      ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', PS1, ...args],
      { windowsHide: true, timeout: 20000 },
      (err, stdout, stderr) => {
        if (err) return reject(new Error((stderr || err.message || '').trim()));
        resolve(stdout.trim());
      }
    );
  });
}

async function getInfo(force) {
  const now = Date.now();
  if (!force && cachedInfo && now - cachedAt < 2000) return cachedInfo;
  const raw = await runPs(['-Action', 'info']);
  cachedInfo = JSON.parse(raw);
  cachedAt = now;
  return cachedInfo;
}


function readBarSize() {
  try {
    const d = JSON.parse(fs.readFileSync(BAR_SIZE_FILE, 'utf8'));
    const px = Number(d.px);
    if (Number.isFinite(px)) return Math.min(16, Math.max(9, px));
  } catch {}
  return DEFAULT_BAR_PX;
}

function writeBarSize(px) {
  fs.mkdirSync(path.dirname(BAR_SIZE_FILE), { recursive: true });
  fs.writeFileSync(BAR_SIZE_FILE, JSON.stringify({ px }) + '\n', 'utf8');
}

function send(res, code, body) {
  const data = JSON.stringify(body);
  res.writeHead(code, {
    'Content-Type': 'application/json; charset=utf-8',
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Headers': 'Content-Type',
    'Access-Control-Allow-Methods': 'GET,POST,OPTIONS',
    'Cache-Control': 'no-store',
  });
  res.end(data);
}

function readBody(req) {
  return new Promise((resolve, reject) => {
    let body = '';
    req.on('data', (c) => {
      body += c;
      if (body.length > 1e6) reject(new Error('corpo grande'));
    });
    req.on('end', () => {
      try {
        resolve(body ? JSON.parse(body) : {});
      } catch (e) {
        reject(e);
      }
    });
    req.on('error', reject);
  });
}

const server = http.createServer(async (req, res) => {
  const url = new URL(req.url, `http://localhost:${PORT}`);
  try {
    if (req.method === 'OPTIONS') return send(res, 204, {});

    if (req.method === 'GET' && url.pathname === '/monitors') {
      const info = await getInfo(url.searchParams.get('refresh') === '1');
      return send(res, 200, info);
    }

    if (req.method === 'POST' && url.pathname === '/resolution') {
      const b = await readBody(req);
      const w = Number(b.width);
      const h = Number(b.height);
      const dev = String(b.device || '');
      if (!dev || !Number.isFinite(w) || !Number.isFinite(h)) {
        return send(res, 400, { ok: false, error: 'device, width e height obrigatórios' });
      }
      const out = await runPs(['-Action', 'setres', '-Device', dev, '-Width', String(w), '-Height', String(h)]);
      log(`setres ${dev} ${w}x${h} -> ${out}`);
      cachedInfo = null;
      return send(res, 200, JSON.parse(out));
    }

    if (req.method === 'POST' && url.pathname === '/textsize') {
      const b = await readBody(req);
      const pct = Number(b.percent);
      if (!Number.isFinite(pct)) return send(res, 400, { ok: false, error: 'percent obrigatório' });
      const out = await runPs(['-Action', 'textsize', '-Percent', String(pct)]);
      log(`textsize ${pct} -> ${out}`);
      cachedInfo = null;
      return send(res, 200, JSON.parse(out));
    }

    if (req.method === 'POST' && url.pathname === '/hdr') {
      const b = await readBody(req);
      const on = b.on;
      if (on !== true && on !== false) return send(res, 400, { ok: false, error: 'on precisa ser true ou false' });
      const out = await runPs(['-Action', 'sethdr', '-On', on ? '1' : '0']);
      log(`hdr ${on ? 'on' : 'off'} -> ${out}`);
      cachedInfo = null;
      return send(res, 200, JSON.parse(out));
    }

    if (req.method === 'GET' && url.pathname === '/barsize') {
      return send(res, 200, { px: readBarSize() });
    }

    if (req.method === 'POST' && url.pathname === '/barsize') {
      const b = await readBody(req);
      const px = Number(b.px);
      if (!Number.isFinite(px)) return send(res, 400, { ok: false, error: 'px obrigatório' });
      const value = Math.min(16, Math.max(9, Math.round(px)));
      writeBarSize(value);
      log(`barsize ${value}px`);
      return send(res, 200, { ok: true, px: value });
    }

    return send(res, 404, { ok: false, error: 'rota desconhecida' });
  } catch (e) {
    log(`erro ${req.method} ${url.pathname}: ${e.message}`);
    return send(res, 500, { ok: false, error: e.message });
  }
});

server.listen(PORT, '127.0.0.1', () => log(`monitor-server escutando em ${PORT}`));
