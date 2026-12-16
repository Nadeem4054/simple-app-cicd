const test = require('node:test');
const assert = require('node:assert');
const server = require('./app');

test('health endpoint returns ok', async () => {
  await new Promise((resolve) => server.listen(0, resolve));
  const res = await fetch(`http://localhost:${server.address().port}/health`);
  assert.strictEqual(res.status, 200);
  assert.deepStrictEqual(await res.json(), { status: 'ok' });
  server.close();
});
