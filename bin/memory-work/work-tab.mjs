export function selectWorkTab(pages, requested) {
  return pages.find(p => {
    if (p.type !== 'page' || (requested && p.id !== requested)) return false;
    const u = new URL(p.url);
    return u.origin === 'https://chatgpt.com' && /^\/local\/[0-9a-f-]{36}$/.test(u.pathname)
      && u.searchParams.get('hostId') === 'durable';
  });
}
