const http = require('http');

const server = http.createServer((req, res) => {
  if (req.url === '/health') {
    res.writeHead(200, { 'Content-Type': 'application/json' });
    return res.end(JSON.stringify({ status: 'ok' }));
  }
  res.writeHead(200, { 'Content-Type': 'text/plain; charset=utf-8' });
  res.end(`Hello from ECS! Version: ${process.env.APP_VERSION || 'local'}\n`);
});

if (require.main === module) {
  server.listen(3000, () => console.log('Server running on port 3000'));
  process.on('SIGTERM', () => server.close(() => process.exit(0)));
}

module.exports = server;
