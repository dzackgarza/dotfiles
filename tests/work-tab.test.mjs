import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import test from 'node:test';
import { selectWorkTab } from '../bin/memory-work/work-tab.mjs';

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
