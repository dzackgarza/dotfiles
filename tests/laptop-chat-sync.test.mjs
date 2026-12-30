import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { createRequire } from 'node:module';
import { homedir } from 'node:os';
import { join } from 'node:path';
import test from 'node:test';
import { pathToFileURL } from 'node:url';

const root = join(homedir(), '.local/opt/chat-on-steroids/headless-80a5aad94');
const manifest = join(root, 'package.json');
const { tsImport } = createRequire(manifest)('tsx/esm/api');
const load = file => tsImport('./src/main/browser-chat/' + file, pathToFileURL(manifest).href);
const { startSync } = await load('sync.ts');
const { openReplica } = await load('replica.ts');

test('hourly listing covers both lists in 31 pages and preserves the last full list on 429', async t => {
  const items = n => Array.from({ length: n }, () => ({
    id: randomUUID(), create_time: 1, update_time: 1,
  }));
  const live = items(1827);
  const archived = items(1173);
  const pages = [];
  const results = [];
  let refuse = false;
  const ok = body => ({ status: 200, body, retryAfter: null });
  async function backend(trigger, method, path) {
    const { pathname, searchParams } = new URL(path, 'https://example.invalid');
    if (pathname === '/backend-api/conversation/init') return ok({ blocked_features: [] });
    if (pathname.startsWith('/backend-api/accounts/')) return ok({ accounts: {} });
    if (pathname === '/backend-api/gizmos/snorlax/sidebar') return ok({ items: [] });
    if (pathname.startsWith('/backend-api/conversation/')) return { status: 413 };
    assert.equal(pathname, '/backend-api/conversations');
    const limit = Number(searchParams.get('limit'));
    const offset = Number(searchParams.get('offset'));
    const list = searchParams.get('is_archived') === 'true' ? archived : live;
    pages.push([limit, offset]);
    if (trigger === 'client start') return ok({ items: [] });
    if (refuse && offset > 0) return { status: 429, retryAfter: 60 };
    return ok({ items: list.slice(offset, offset + limit) });
  }
  const replica = openReplica(':memory:', 'fixture');
  replica.setMeta('complete_list_at', new Date(0).toISOString());
  const sync = startSync(replica, backend, event => {
    if (event.phase === 'ended') results.push(event);
  }, { page: 0, body: 0, check: 3600000 });
  t.after(() => { sync.stop(); replica.close(); });
  await sync.idle();
  assert.deepEqual(pages.splice(0), [[20, 0]]);
  await sync.synchronize('scheduled synchronization', null);
  assert.equal(results[0].error, null);
  assert.equal(results[0].listed, 3000);
  assert.equal(pages.length, 31);
  for (const row of live) assert.equal(replica.row(row.id).archived, 0);
  for (const row of archived) assert.equal(replica.row(row.id).archived, 1);

  pages.length = 0;
  refuse = true;
  live.unshift(...items(1));
  const lastComplete = replica.meta('complete_list_at');
  await sync.synchronize('scheduled synchronization', null);
  assert.match(results[1].error, /429/);
  assert.deepEqual(pages, [[100, 0], [100, 100]]);
  assert.equal(replica.meta('complete_list_at'), lastComplete);
  assert.equal(replica.row(live[0].id), null);
  assert.equal(replica.row(archived.at(-1).id).archived, 1);
});
