const express = require('express');
const axios = require('axios');
const jwt = require('jsonwebtoken');
const bodyParser = require('body-parser');

const app = express();
app.use(bodyParser.json());

const SECRET = 'lab_secret_key'; 
app.post('/login', (req, res) => {
  const { username } = req.body || {};
  if (!username) return res.status(400).json({ error: 'username required' });
  const token = jwt.sign({ username }, SECRET, { expiresIn: '1h' });
  res.json({ token });
});

function requireAuth(req, res, next) {
  const h = req.headers['authorization'];
  if (!h) return res.status(401).json({ error: 'missing authorization header' });
  const parts = h.split(' ');
  if (parts.length !== 2) return res.status(401).json({ error: 'bad authorization header' });
  const token = parts[1];
  try {
    jwt.verify(token, SECRET);
    return next();
  } catch (err) {
    return res.status(401).json({ error: 'invalid token' });
  }
}

app.get('/fetch', requireAuth, async (req, res) => {
  const target = req.query.url;
  if (!target) return res.status(400).json({ error: 'url query param required' });
  try {
    const r = await axios.get(target, { timeout: 5000 });
    res.json({ data: typeof r.data === 'string' ? r.data : r.data });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

app.get('/', (req, res) => res.send('SSRF lab app (vulnerable). POST /login then GET /fetch?url=...'));

app.listen(3000, '0.0.0.0', () => console.log('App listening on 3000'));
