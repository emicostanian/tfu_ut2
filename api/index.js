require('dotenv').config();
const express = require('express');
const bodyParser = require('body-parser');
const bcrypt = require('bcrypt');
const jwt = require('jsonwebtoken');
const axios = require('axios');
const { db, init } = require('./db');

const JWT_SECRET = process.env.JWT_SECRET || 'dev_secret';
const NOTIFIER_URL = process.env.NOTIFIER_URL || 'http://localhost:4000/notify';
const INSTANCE_ID = process.env.INSTANCE_ID || 'api-local';

init();

const app = express();
app.use(bodyParser.json());

function authMiddleware(req, res, next) {
  const auth = req.headers.authorization;
  if (!auth) return res.status(401).json({ error: 'No token' });
  const token = auth.split(' ')[1];
  try {
    const payload = jwt.verify(token, JWT_SECRET);
    req.user = payload;
    next();
  } catch (e) {
    return res.status(401).json({ error: 'Invalid token' });
  }
}

async function callWithRetry(url, payload, attempts = 3, delayMs = 300) {
  let lastErr;
  for (let i = 1; i <= attempts; i++) {
    try {
      const r = await axios.post(url, payload, { timeout: 2000 });
      return r.data;
    } catch (err) {
      lastErr = err;
      if (i < attempts) {
        await new Promise(r => setTimeout(r, delayMs * Math.pow(2, i-1)));
      }
    }
  }
  throw lastErr;
}

app.get('/health', (req, res) => {
  res.json({ ok: true, instance: INSTANCE_ID });
});

app.post('/auth/register', async (req, res) => {
  const { username, password, role } = req.body;
  if (!username || !password) return res.status(400).json({ error: 'username & password required' });
  const hash = await bcrypt.hash(password, 10);
  db.run('INSERT INTO users (username, password_hash, role) VALUES (?, ?, ?)', [username, hash, role || 'user'], function(err) {
    if (err) return res.status(400).json({ error: 'user exists or db error', detail: err.message });
    res.json({ id: this.lastID });
  });
});

app.post('/auth/login', (req, res) => {
  const { username, password } = req.body;
  db.get('SELECT * FROM users WHERE username = ?', [username], async (err, row) => {
    if (err || !row) return res.status(401).json({ error: 'invalid credentials' });
    const ok = await bcrypt.compare(password, row.password_hash);
    if (!ok) return res.status(401).json({ error: 'invalid credentials' });
    const token = jwt.sign({ id: row.id, username: row.username, role: row.role }, JWT_SECRET, { expiresIn: '1h' });
    res.json({ token });
  });
});

app.get('/tasks', authMiddleware, (req, res) => {
  db.all('SELECT * FROM tasks', [], (err, rows) => {
    if (err) return res.status(500).json({ error: err.message });
    res.json({ instance: INSTANCE_ID, tasks: rows });
  });
});

app.post('/tasks', authMiddleware, async (req, res) => {
  const { title } = req.body;
  if (!title) return res.status(400).json({ error: 'title required' });
  db.run('INSERT INTO tasks (title, owner) VALUES (?, ?)', [title, req.user.id], async function(err) {
    if (err) return res.status(500).json({ error: err.message });
    const taskId = this.lastID;
    try {
      await callWithRetry(NOTIFIER_URL, { taskId, title, owner: req.user.username }, 3, 300);
      db.get('SELECT * FROM tasks WHERE id = ?', [taskId], (e, row) => {
        res.json({ instance: INSTANCE_ID, task: row, notified: true });
      });
    } catch (err) {
      db.get('SELECT * FROM tasks WHERE id = ?', [taskId], (e, row) => {
        res.status(201).json({ instance: INSTANCE_ID, task: row, notified: false, notifier_error: err.message });
      });
    }
  });
});

app.delete('/tasks/:id', authMiddleware, (req, res) => {
  if (!req.user || req.user.role !== 'admin') return res.status(403).json({ error: 'only admin' });
  const id = req.params.id;
  db.run('DELETE FROM tasks WHERE id = ?', [id], function(err) {
    if (err) return res.status(500).json({ error: err.message });
    res.json({ deleted: this.changes });
  });
});

const port = process.env.PORT || 3000;
app.listen(port, () => {
  console.log(`${INSTANCE_ID} listening on ${port}`);
});
