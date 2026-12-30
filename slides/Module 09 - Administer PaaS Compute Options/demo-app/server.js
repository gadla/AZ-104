const http = require('http');
const os = require('os');
const { version } = require('./package.json');

const port = process.env.PORT || 8080;

function info() {
  return {
    appVersion: version,
    release: process.env.DEMO_RELEASE || 'not set',
    environment: process.env.DEMO_ENV || 'not set',
    hostname: os.hostname(),
    instanceId: process.env.WEBSITE_INSTANCE_ID || 'local',
    timeUtc: new Date().toISOString(),
  };
}

http.createServer((req, res) => {
  const data = info();

  if (req.url === '/api') {
    res.writeHead(200, { 'Content-Type': 'application/json' });
    res.end(JSON.stringify(data, null, 2));
    return;
  }

  res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' });
  res.end(`<!doctype html>
<html>
<head>
  <meta charset="utf-8">
  <title>AZ-104 Module 9 demo</title>
  <style>
    body { font-family: "Segoe UI", Arial, sans-serif; margin: 40px; color: #17365b; }
    td { padding: 6px 24px 6px 0; }
  </style>
</head>
<body>
  <h1>AZ-104 Module 9 demo app</h1>
  <table>
    <tr><td>App version (package.json)</td><td>${data.appVersion}</td></tr>
    <tr><td>Release (DEMO_RELEASE)</td><td>${data.release}</td></tr>
    <tr><td>Environment (DEMO_ENV)</td><td>${data.environment}</td></tr>
    <tr><td>Instance hostname</td><td>${data.hostname}</td></tr>
    <tr><td>Instance ID</td><td>${data.instanceId}</td></tr>
    <tr><td>Time (UTC)</td><td>${data.timeUtc}</td></tr>
  </table>
  <p>Refresh the page during scale out to see which instance answers. JSON: <a href="/api">/api</a></p>
</body>
</html>`);
}).listen(port, () => console.log(`Listening on port ${port}`));
