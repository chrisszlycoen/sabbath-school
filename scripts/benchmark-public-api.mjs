import { performance } from 'node:perf_hooks';

const base = (process.argv[2] || 'https://api.diamondhardware.co/rcasda').replace(/\/$/, '');
const samples = Number(process.argv[3] || 6);
if (!Number.isInteger(samples) || samples < 2 || samples > 50) throw new Error('Choose 2–50 samples.');
const endpoints = [
  ['health baseline', '/api/health'],
  ['catalogue', '/api/mobile/v1?resource=catalog&language=rw'],
  ['daily verse', '/api/mobile/v1?resource=verse&language=rw'],
  ['Bible books', '/api/mobile/v1?resource=books&translation=bysb&language=rw'],
  ['Bible chapter', '/api/mobile/v1?resource=chapter&translation=bysb&book=John&chapter=3&language=rw'],
  ['hymn', '/api/mobile/v1?resource=hymn&collection=sda-hymnal-rw&number=100&language=rw'],
  ['publications', '/api/library/v1?resource=catalog'],
  ['sunset', '/api/sunset?town=kigali'],
  ['current lesson rw', '/api/sabbath-school/current?language=rw'],
  ['current lesson en', '/api/sabbath-school/current?language=en'],
];
let failed = false;
for (const [endpoint, path] of endpoints) {
  const runs = [];
  const statuses = [];
  const server = [];
  for (let i = 0; i < samples; i++) {
    const start = performance.now();
    try {
      const response = await fetch(base + path, { signal: AbortSignal.timeout(30000), headers: { Accept: 'application/json' } });
      await response.arrayBuffer();
      runs.push(performance.now() - start);
      statuses.push(response.status);
      server.push(response.headers.get('server-timing'));
    } catch (error) {
      statuses.push(error.cause?.code || error.name);
      runs.push(performance.now() - start);
    }
  }
  const warm = runs.slice(1).sort((a,b) => a-b);
  const p95 = warm[Math.ceil(warm.length * .95) - 1];
  const success = statuses.every(status => status === 200);
  failed ||= !success || p95 > 500;
  console.log(JSON.stringify({ endpoint, firstObservedMs: Math.round(runs[0]), warmP50Ms: Math.round(warm[Math.ceil(warm.length * .5)-1]), warmP95Ms: Math.round(p95), meets500ms: success && p95 <= 500, statuses, serverTiming: server.at(-1) }));
}
process.exitCode = failed ? 1 : 0;
