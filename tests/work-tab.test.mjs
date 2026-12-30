import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import test from 'node:test';
import { selectWorkTab, workPages } from '../bin/memory-work/work-tab.mjs';

test('an uncommitted navigation does not hide the open durable Work page', () => {
  const work = 'https://chatgpt.com/local/' + randomUUID();
  const pages = [
    { type: 'page', id: 'opening', url: '' },
    { type: 'page', id: 'local', url: work + '?hostId=local' },
    { type: 'page', id: 'first', url: work + '?hostId=durable' },
    { type: 'page', id: 'second', url: work + '?hostId=durable' },
  ];
  assert.equal(selectWorkTab(pages).id, 'first');
  assert.equal(selectWorkTab(pages, 'second').id, 'second');
  assert.equal(selectWorkTab(pages, 'local'), undefined);
});

test('large Work items use small pages without reordering or losing rows at cursors', async () => {
  const ids = Array.from({ length: 103 }, () => randomUUID());
  const requests = [];
  async function read(method, { limit, cursor, sortDirection }) {
    assert.equal(method, 'thread/items/list');
    assert.equal(sortDirection, 'desc');
    requests.push(limit);
    const start = cursor === undefined ? 0 : ids.indexOf(cursor) + 1;
    const data = ids.slice(start, start + limit);
    return { data, nextCursor: start + data.length < ids.length ? data.at(-1) : null };
  }
  const rows = workPages(read, 'thread/items/list', { sortDirection: 'desc' });
  assert.deepEqual(await Array.fromAsync(rows), ids);
  assert.deepEqual(requests, [25, 25, 25, 25, 25]);
});

test('Work metadata keeps full pages and refuses a repeated cursor', async () => {
  for (const method of ['thread/list', 'thread/turns/list']) {
    const rows = workPages(async (_, { limit }) => {
      assert.equal(limit, 100);
      return { data: [], nextCursor: 'same' };
    }, method, {});
    await assert.rejects(Array.fromAsync(rows), /repeated cursor/);
  }
});
