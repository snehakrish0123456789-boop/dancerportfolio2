const http = require('http');
const fs = require('fs');
const path = require('path');

const PORT = process.env.PORT || 8000;
const ROOT = __dirname;
const DATA_DIR = path.join(ROOT, 'data');
const DB_PATH = path.join(DATA_DIR, 'database.json');

if (!fs.existsSync(DATA_DIR)) fs.mkdirSync(DATA_DIR, { recursive: true });
if (!fs.existsSync(DB_PATH)) {
  fs.writeFileSync(DB_PATH, JSON.stringify({ bookings: [], contacts: [] }, null, 2));
}

function readDb() {
  try {
    const parsed = JSON.parse(fs.readFileSync(DB_PATH, 'utf8'));
    return {
      bookings: Array.isArray(parsed.bookings) ? parsed.bookings : [],
      contacts: Array.isArray(parsed.contacts) ? parsed.contacts : []
    };
  } catch {
    return { bookings: [], contacts: [] };
  }
}

function saveDb(db) {
  fs.writeFileSync(DB_PATH, JSON.stringify(db, null, 2));
}

function sendJson(res, status, data) {
  const payload = JSON.stringify(data);
  res.writeHead(status, {
    'Content-Type': 'application/json; charset=utf-8',
    'Cache-Control': 'no-store'
  });
  res.end(payload);
}

function readBody(req) {
  return new Promise((resolve, reject) => {
    let body = '';
    req.on('data', (chunk) => {
      body += chunk;
      if (body.length > 1e6) req.destroy();
    });
    req.on('end', () => resolve(body));
    req.on('error', reject);
  });
}

const MIME = {
  '.html': 'text/html; charset=utf-8',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.png': 'image/png',
  '.css': 'text/css; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.txt': 'text/plain; charset=utf-8'
};

const server = http.createServer(async (req, res) => {
  try {
    const urlObj = new URL(req.url, `http://${req.headers.host || 'localhost'}`);
    const reqPath = urlObj.pathname;

    if (reqPath === '/api/bookings') {
      if (req.method === 'GET') {
        const db = readDb();
        const num = urlObj.searchParams.get('num');
        if (num) {
          const match = db.bookings.find((b) => b.bookingNumber === num);
          return match
            ? sendJson(res, 200, match)
            : sendJson(res, 404, { error: 'Booking not found' });
        }
        return sendJson(res, 200, { bookings: db.bookings });
      }
      if (req.method === 'POST') {
        const body = JSON.parse((await readBody(req)) || '{}');
        const db = readDb();
        const used = new Set(db.bookings.map((b) => b.bookingNumber));
        let num;
        do {
          num = String(Math.floor(1000 + Math.random() * 9000));
        } while (used.has(num));

        const entry = {
          bookingNumber: num,
          date: String(body.date || ''),
          time: String(body.time || ''),
          goal: String(body.goal || ''),
          notes: String(body.notes || ''),
          createdAt: new Date().toISOString()
        };
        db.bookings.push(entry);
        saveDb(db);
        return sendJson(res, 201, entry);
      }
    }

    if (reqPath === '/api/contacts') {
      if (req.method === 'GET') {
        return sendJson(res, 200, { contacts: readDb().contacts });
      }
      if (req.method === 'POST') {
        const body = JSON.parse((await readBody(req)) || '{}');
        const db = readDb();
        const entry = {
          id: db.contacts.length + 1,
          name: String(body.name || ''),
          phone: String(body.phone || ''),
          service: String(body.service || ''),
          message: String(body.message || ''),
          createdAt: new Date().toISOString()
        };
        db.contacts.push(entry);
        saveDb(db);
        return sendJson(res, 201, entry);
      }
    }

    const rel = reqPath === '/' ? 'index.html' : reqPath.replace(/^\/+/, '');
    if (rel.startsWith('data/')) {
      res.writeHead(403);
      return res.end('Forbidden');
    }

    const fullPath = path.resolve(ROOT, rel);
    if (!fullPath.startsWith(ROOT) || !fs.existsSync(fullPath) || !fs.statSync(fullPath).isFile()) {
      res.writeHead(404);
      return res.end('Not Found');
    }

    const ext = path.extname(fullPath).toLowerCase();
    res.writeHead(200, {
      'Content-Type': MIME[ext] || 'application/octet-stream',
      'Cache-Control': ext === '.html' ? 'no-cache, no-store, must-revalidate' : 'public, max-age=3600'
    });
    fs.createReadStream(fullPath).pipe(res);
  } catch (err) {
    res.writeHead(500);
    res.end('Internal Server Error');
  }
});

server.listen(PORT, () => {
  console.log(`SERVING http://localhost:${PORT}/ FROM ${ROOT}`);
});
