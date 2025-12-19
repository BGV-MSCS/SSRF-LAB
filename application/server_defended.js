// server_defended.js
// Defended SSRF lab: detection + prevention + deception
// No JWT/auth: easier demo from attacker machine
// Logs:
//   /home/ec2-user/app_ssrf_detection.log
//   /home/ec2-user/app_deception.log
//   /home/ec2-user/app_access.log

const express = require('express');
const axios = require('axios');
const bodyParser = require('body-parser');
const dns = require('dns').promises;
const net = require('net');
const fs = require('fs');
const { URL } = require('url');

const app = express();
app.use(bodyParser.json());

const PORT = process.env.PORT || 3000;
const BIND = '0.0.0.0';

// Configure allowlist for safe outbound domains used in demo
const ALLOWLIST = [
  'example.com',
  'httpbin.org',
  'api.github.com'
];

// Log file paths
const DETECTION_LOG = '/home/ec2-user/app_ssrf_detection.log';
const DECEPTION_LOG = '/home/ec2-user/app_deception.log';
const ACCESS_LOG = '/home/ec2-user/app_access.log';

function appendJson(path, obj) {
  try {
    fs.appendFileSync(path, JSON.stringify(obj) + '\n');
  } catch (e) {
    console.error('LOG WRITE ERROR', path, e.message);
  }
}

function isPrivateIp(ip) {
  if (!net.isIP(ip)) return false;
  if (ip.startsWith('10.')) return true;
  if (ip.startsWith('127.')) return true;
  if (ip.startsWith('169.254.')) return true;
  if (ip.startsWith('192.168.')) return true;
  if (ip.startsWith('172.')) {
    const second = parseInt(ip.split('.')[1], 10);
    if (second >= 16 && second <= 31) return true;
  }
  if (ip === '::1' || ip.startsWith('fc') || ip.startsWith('fd')) return true;
  return false;
}

function hostnameAllowlisted(hostname, fullUrl) {
  if (!hostname) return false;
  if (ALLOWLIST.includes(hostname)) return true;
  // allow subdomains of allowed domains
  for (const d of ALLOWLIST) {
    if (hostname === d) return true;
    if (hostname.endsWith('.' + d)) return true;
  }
  return false;
}

function makeFakeCreds() {
  return {
    AccessKeyId: 'FAKE-DO-NOT-USE-' + Math.random().toString(36).slice(2,10).toUpperCase(),
    SecretAccessKey: 'FAKE-SECRET-' + Math.random().toString(36).slice(2,14),
    Token: 'FAKE-TOKEN-' + Math.random().toString(36).slice(2,14),
    Expiration: '2099-01-01T00:00:00Z'
  };
}

app.get('/fetch', async (req, res) => {
  const target = req.query.url;
  const srcIp = req.headers['x-forwarded-for'] || req.connection.remoteAddress || req.ip || 'unknown';
  const base = { time: new Date().toISOString(), source_ip: srcIp, target };

  if (!target) {
    appendJson(ACCESS_LOG, { ...base, result: 'missing_url' });
    return res.status(400).json({ error: 'url query param required' });
  }

  let parsed;
  try {
    parsed = new URL(target);
  } catch (e) {
    appendJson(DETECTION_LOG, { ...base, reason: 'invalid_url', err: e.message });
    return res.status(400).json({ error: 'invalid url' });
  }

  const hostname = parsed.hostname;
  const path = parsed.pathname + (parsed.search || '');

  // Immediate IMDS detection (metadata host)
  if (hostname === '169.254.169.254') {
    appendJson(DETECTION_LOG, { ...base, reason: 'imds_access_attempt', hostname, path });

    // If the attacker asks for the role list path -> return fake role name
    if (path.includes('/latest/meta-data/iam/security-credentials')) {
      // If requesting role-list (no role appended) return fake role name
      if (path.endsWith('/security-credentials') || path.endsWith('security-credentials/')) {
        const fakeRole = 'fake-role-ssrf';
        appendJson(DECEPTION_LOG, { ...base, action: 'returned_fake_role', fake_role: fakeRole });
        return res.status(200).send(fakeRole);
      }
      // If requesting creds for a role -> return fake creds JSON
      const fakeCreds = makeFakeCreds();
      appendJson(DECEPTION_LOG, { ...base, action: 'returned_fake_creds', preview: { AccessKeyId: fakeCreds.AccessKeyId }});
      return res.status(200).json(fakeCreds);
    }

    // Generic deception fallback
    appendJson(DECEPTION_LOG, { ...base, action: 'returned_fake_generic' });
    return res.status(200).json({ message: 'Not available' });
  }

  // Allowlist check
  if (!hostnameAllowlisted(hostname, target)) {
    appendJson(DETECTION_LOG, { ...base, reason: 'not_allowlisted', hostname });
    return res.status(403).json({ error: 'Blocked: destination not allowlisted' });
  }

  // DNS resolve and check for private IPs
  try {
    const records = await dns.lookup(hostname, { all: true });
    for (const r of records) {
      if (isPrivateIp(r.address)) {
        appendJson(DETECTION_LOG, { ...base, reason: 'resolved_to_private_ip', hostname, resolved: r.address });
        return res.status(403).json({ error: 'Blocked: resolved to internal/private IP' });
      }
    }
  } catch (e) {
    appendJson(DETECTION_LOG, { ...base, reason: 'dns_lookup_failed', err: e.message, hostname });
    return res.status(500).json({ error: 'dns lookup failed' });
  }

  // Perform an external request with limited timeout and zero redirects
  try {
    const r = await axios.get(target, { timeout: 5000, maxRedirects: 0, responseType: 'text' });
    appendJson(ACCESS_LOG, { ...base, result: 'ok', status: r.status });
    return res.json({ data: r.data });
  } catch (err) {
    appendJson(DETECTION_LOG, { ...base, reason: 'fetch_error', err: err.message });
    return res.status(500).json({ error: err.message });
  }
});

app.get('/', (req, res) => res.send('SSRF lab defended. Use GET /fetch?url=...'));

// small health endpoint to view logs count quickly
app.get('/_status', (req, res) => {
  const stats = {};
  try { stats.detections = fs.readFileSync(DETECTION_LOG, 'utf8').split('\n').filter(Boolean).length } catch(e){ stats.detections = 0 }
  try { stats.deceptions = fs.readFileSync(DECEPTION_LOG, 'utf8').split('\n').filter(Boolean).length } catch(e){ stats.deceptions = 0 }
  try { stats.accesses = fs.readFileSync(ACCESS_LOG, 'utf8').split('\n').filter(Boolean).length } catch(e){ stats.accesses = 0 }
  res.json({ time: new Date().toISOString(), stats });
});

app.listen(PORT, BIND, () => {
  appendJson(ACCESS_LOG, { time: new Date().toISOString(), event: 'server_start', port: PORT });
  console.log(`Defended SSRF app listening on ${PORT}`);
});
