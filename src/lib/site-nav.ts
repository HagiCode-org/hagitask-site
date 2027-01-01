// The header's navigation and language list. Shared by the Header component (server render) and the layout script
// that swaps the labels when a reader switches language in place (no per-language URL).
export const SITE_NAV = [
  { id: 'catalog', href: '/', label: { 'en-US': 'Catalog', 'zh-CN': '目录' } },
  { id: 'schemas', href: '/schemas/', label: { 'en-US': 'Schemas', 'zh-CN': 'Schema' } },
  { id: 'community', href: 'https://github.com/HagiCode-org/hagitask', external: true, label: { 'en-US': 'Community', 'zh-CN': '社区' } },
];

export const SITE_LANGUAGES = [
  { lang: 'en-US', label: 'EN' },
  { lang: 'zh-CN', label: '中文' },
];
