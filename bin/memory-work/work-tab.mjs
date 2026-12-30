export function selectWorkTab(pages, requested) {
  return pages.find(p => {
    if (p.type !== 'page' || (requested && p.id !== requested)) return false;
    const u = URL.parse(p.url);
    return u?.origin === 'https://chatgpt.com' && /^\/local\/[0-9a-f-]{36}$/.test(u.pathname)
      && u.searchParams.get('hostId') === 'durable';
  });
}

export async function* workPages(read, method, params) {
  const limit = method === 'thread/items/list' ? 25 : 100;
  let cursor;
  const cursors = new Set();
  do {
    const page = await read(method, { ...params, limit, cursor });
    if (!Array.isArray(page.data) || !Object.hasOwn(page, 'nextCursor')) throw Error('invalid page');
    yield* page.data;
    cursor = page.nextCursor;
    if (cursors.has(cursor)) throw Error('repeated cursor');
    cursors.add(cursor);
  } while (cursor != null);
}
