/* FinFlow Console — dependency-free single-page admin.
   All user-controlled values are inserted with textContent / DOM nodes. */

const ICONS = {
  overview: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="3" width="7" height="7" rx="2"/><rect x="14" y="3" width="7" height="7" rx="2"/><rect x="3" y="14" width="7" height="7" rx="2"/><rect x="14" y="14" width="7" height="7" rx="2"/></svg>',
  users: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2"/><circle cx="9" cy="7" r="4"/><path d="M22 21v-2a4 4 0 0 0-3-3.87"/><path d="M16 3.13a4 4 0 0 1 0 7.75"/></svg>',
  cards: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><rect x="2.5" y="5" width="19" height="14" rx="3"/><path d="M2.5 10h19"/><path d="M6.5 15h4"/></svg>',
  projects: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="3" width="7" height="7" rx="1.8"/><rect x="14" y="3" width="7" height="7" rx="1.8"/><rect x="3" y="14" width="7" height="7" rx="1.8"/><path d="M14 17.5h7M17.5 14v7"/></svg>',
  search: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><circle cx="11" cy="11" r="7"/><path d="m20 20-3.2-3.2"/></svg>',
  refresh: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M20 11a8 8 0 0 0-14.9-3.9L4 8"/><path d="M4 4v4h4"/><path d="M4 13a8 8 0 0 0 14.9 3.9L20 16"/><path d="M20 20v-4h-4"/></svg>',
  plus: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"><path d="M12 5v14M5 12h14"/></svg>',
  x: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"><path d="m6 6 12 12M18 6 6 18"/></svg>',
  logout: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4"/><path d="m16 17 5-5-5-5"/><path d="M21 12H9"/></svg>',
  chevronRight: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="m9 6 6 6-6 6"/></svg>',
  chevronDown: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="m6 9 6 6 6-6"/></svg>',
  sun: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"><circle cx="12" cy="12" r="4"/><path d="M12 2v2M12 20v2M4.93 4.93l1.41 1.41M17.66 17.66l1.41 1.41M2 12h2M20 12h2M4.93 19.07l1.41-1.41M17.66 6.34l1.41-1.41"/></svg>',
  moon: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M21 12.8A9 9 0 1 1 11.2 3 7 7 0 0 0 21 12.8Z"/></svg>',
  system: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8"><circle cx="12" cy="12" r="9"/><path d="M12 3a9 9 0 0 0 0 18Z" fill="currentColor" stroke="none"/></svg>',
  check: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="m5 12 4 4L19 6"/></svg>',
  alert: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"><circle cx="12" cy="12" r="9"/><path d="M12 8v4"/><path d="M12 16h.01"/></svg>',
  mail: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="5" width="18" height="14" rx="3"/><path d="m4 7 8 6 8-6"/></svg>',
  lock: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><rect x="4" y="10" width="16" height="11" rx="3"/><path d="M8 10V7a4 4 0 0 1 8 0v3"/></svg>',
  folder: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M3 7.5A2.5 2.5 0 0 1 5.5 5H9l2 2.2h7.5A2.5 2.5 0 0 1 21 9.7v7.8a2.5 2.5 0 0 1-2.5 2.5h-13A2.5 2.5 0 0 1 3 17.5Z"/></svg>',
  arrowUpRight: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M7 17 17 7M8 7h9v9"/></svg>',
  calendar: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="5" width="18" height="16" rx="3"/><path d="M8 3v4M16 3v4M3 10h18"/></svg>',
  activity: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M3 12h4l2.5-7 5 14 2.5-7h4"/></svg>',
  bank: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="m3 9 9-5 9 5"/><path d="M5 10v8M9 10v8M15 10v8M19 10v8M3 21h18"/></svg>'
};

const THEME_ASSETS = {
  'obsidian-premium': '/assets/card-themes/obsidian-premium.svg',
  'deep-ocean-geometric': '/assets/card-themes/deep-ocean-geometric.svg',
  'cobalt-orbit': '/assets/card-themes/cobalt-orbit.svg',
  'titanium-platinum': '/assets/card-themes/titanium-platinum.svg',
  'emerald-architecture': '/assets/card-themes/emerald-architecture.svg',
  'pearl-linework': '/assets/card-themes/pearl-linework.svg',
  'polyhedral-signature': '/assets/card-themes/polyhedral-signature.svg',
  'graphite-facets': '/assets/card-themes/graphite-facets.svg',
  'heritage-red': '/assets/card-themes/heritage-red.svg'
};
const LIGHT_ART_THEMES = new Set(['titanium-platinum', 'pearl-linework']);
const NETWORK_ASSETS = {
  visa: { file: 'NetworkVisa.svg', label: 'Visa', template: true },
  mastercard: { file: 'NetworkMastercard.svg', label: 'Mastercard', template: false },
  unionpay: { file: 'NetworkUnionPay.svg', label: 'UnionPay', template: false },
  amex: { file: 'NetworkAmex.svg', label: 'American Express', template: false },
  jcb: { file: 'NetworkJCB.svg', label: 'JCB', template: false },
  discover: { file: 'NetworkDiscover.svg', label: 'Discover', template: true }
};
const AVATAR_COLORS = ['#2A57D6', '#0B7DB8', '#6D4BC8', '#B87912', '#4D5864', '#C9465A', '#2463D4', '#8C5A9E'];
const PROJECT_ACCENTS = ['#5AD9F5', '#3478F6', '#D4AF37', '#FF657A', '#9A70FF'];
const ROUTES = [
  { id: 'overview', label: '总览', icon: 'overview' },
  { id: 'users', label: '用户', icon: 'users' },
  { id: 'cards', label: '卡片', icon: 'cards' },
  { id: 'projects', label: '项目', icon: 'projects' }
];
const ROUTE_IDS = new Set(ROUTES.map((route) => route.id));
const MAX_SYNC_POLL_MS = 12000;

const state = {
  status: null,
  admin: null,
  projects: [],
  project: null,
  route: 'overview',
  sync: null,
  syncInFlight: false,
  themePreference: getStoredTheme(),
  viewRequest: 0,
  users: freshUsersState(),
  cards: freshCardsState(),
  overlayKeydown: null,
  overlayPreviousFocus: null,
  bootSyncError: null
};

function freshUsersState() {
  return {
    query: '',
    filter: 'all',
    sort: 'recent',
    items: [],
    total: 0,
    loading: false,
    loadMoreLoading: false,
    initialized: false,
    error: null,
    token: 0,
    searchTimer: null
  };
}

function freshCardsState() {
  return {
    query: '',
    items: [],
    loading: false,
    initialized: false,
    error: null,
    token: 0,
    searchTimer: null
  };
}

function resetProjectData() {
  state.users = freshUsersState();
  state.cards = freshCardsState();
  state.sync = null;
  state.syncInFlight = false;
}

/* ------------------------------------------------------------------ *
 * DOM helpers
 * ------------------------------------------------------------------ */

function appendChildren(parent, children) {
  for (const child of children.flat(Infinity)) {
    if (child === null || child === undefined || child === false) continue;
    if (child instanceof Node) parent.appendChild(child);
    else parent.appendChild(document.createTextNode(String(child)));
  }
}

function el(tag, attributes = {}, ...children) {
  const node = document.createElement(tag);
  for (const [key, value] of Object.entries(attributes || {})) {
    if (value === null || value === undefined || value === false) continue;
    if (key === 'class') node.className = value;
    else if (key === 'text') node.textContent = value;
    else if (key === 'html') node.innerHTML = value;
    else if (key === 'style' && typeof value === 'object') Object.assign(node.style, value);
    else if (key === 'dataset' && value && typeof value === 'object') Object.assign(node.dataset, value);
    else if (key.startsWith('on') && typeof value === 'function') {
      node.addEventListener(key.slice(2).toLowerCase(), value);
    } else if (value === true) node.setAttribute(key, '');
    else node.setAttribute(key, String(value));
  }
  appendChildren(node, children);
  return node;
}

function icon(name, extraClass = '') {
  return el('span', {
    class: `icon ${extraClass}`.trim(),
    'aria-hidden': 'true',
    html: ICONS[name] || ''
  });
}

function spinner() {
  return el('span', { class: 'spinner', 'aria-hidden': 'true' });
}

function iconButton(name, label, onclick, { className = '', title = label } = {}) {
  return el('button', {
    type: 'button',
    class: `btn btn--icon ${className}`.trim(),
    'aria-label': label,
    title,
    onclick
  }, icon(name));
}

function setIconButtonLoading(button, loading) {
  if (!button) return;
  if (loading) {
    if (!button.dataset.originalHtml) button.dataset.originalHtml = button.innerHTML;
    button.disabled = true;
    button.replaceChildren(spinner());
  } else {
    button.disabled = false;
    if (button.dataset.originalHtml) button.innerHTML = button.dataset.originalHtml;
  }
}

function setButtonLoading(button, loading, loadingLabel = '请稍候') {
  if (!button) return;
  if (loading) {
    if (!button.dataset.originalHtml) button.dataset.originalHtml = button.innerHTML;
    button.disabled = true;
    button.replaceChildren(spinner(), document.createTextNode(loadingLabel));
  } else {
    button.disabled = false;
    if (button.dataset.originalHtml) button.innerHTML = button.dataset.originalHtml;
  }
}

/* ------------------------------------------------------------------ *
 * Theme
 * ------------------------------------------------------------------ */

function getStoredTheme() {
  try {
    const value = localStorage.getItem('finflow.console.theme');
    return ['system', 'light', 'dark'].includes(value) ? value : 'system';
  } catch {
    return 'system';
  }
}

const darkMedia = window.matchMedia('(prefers-color-scheme: dark)');

function applyTheme() {
  const preference = state.themePreference;
  const dark = preference === 'dark' || (preference === 'system' && darkMedia.matches);
  document.documentElement.dataset.theme = dark ? 'dark' : 'light';
  document.documentElement.dataset.themePreference = preference;
  document.querySelector('meta[name="theme-color"]')?.setAttribute('content', dark ? '#090C10' : '#F4F6F8');
}

function themeLabel(preference) {
  if (preference === 'light') return '外观：浅色';
  if (preference === 'dark') return '外观：深色';
  return '外观：跟随系统';
}

function themeIconName(preference) {
  if (preference === 'light') return 'sun';
  if (preference === 'dark') return 'moon';
  return 'system';
}

function updateThemeButtons() {
  document.querySelectorAll('.theme-toggle').forEach((button) => {
    button.replaceChildren(icon(themeIconName(state.themePreference)));
    button.setAttribute('aria-label', themeLabel(state.themePreference));
    button.title = '切换外观';
  });
}

function cycleTheme() {
  const order = ['system', 'light', 'dark'];
  const index = order.indexOf(state.themePreference);
  state.themePreference = order[(index + 1) % order.length];
  try {
    localStorage.setItem('finflow.console.theme', state.themePreference);
  } catch {
    // Private mode: appearance still applies for this session.
  }
  applyTheme();
  updateThemeButtons();
}

function makeThemeButton(extraClass = '') {
  return iconButton(
    themeIconName(state.themePreference),
    themeLabel(state.themePreference),
    cycleTheme,
    { className: `theme-toggle ${extraClass}`.trim(), title: '切换外观' }
  );
}

darkMedia.addEventListener?.('change', () => {
  if (state.themePreference === 'system') applyTheme();
});

/* ------------------------------------------------------------------ *
 * Formatting
 * ------------------------------------------------------------------ */

const CURRENCY_SYMBOLS = {
  CNY: '¥', USD: '$', EUR: '€', GBP: '£', JPY: '¥', HKD: 'HK$', TWD: 'NT$',
  KRW: '₩', SGD: 'S$', AUD: 'A$', CAD: 'C$', CHF: 'Fr', INR: '₹', THB: '฿'
};

function formatMoney(value, currency = 'CNY') {
  const raw = String(value ?? '0').trim();
  const match = /^(-?)(\d+)(?:\.(\d+))?$/.exec(raw);
  if (!match) return `${currency} ${raw}`;
  const negative = match[1] === '-';
  const digits = `${match[2]}.${(match[3] || '').padEnd(3, '0').slice(0, 3)}`;
  let [integer, fraction] = digits.split('.');
  const third = Number(fraction[2] || '0');
  let minor = BigInt(`${integer}${fraction.slice(0, 2)}`);
  if (third >= 5) minor += 1n;
  if (minor === 0n) {
    const symbol = CURRENCY_SYMBOLS[currency] || `${currency} `;
    return `${symbol}0.00`;
  }
  const whole = (minor / 100n).toString().replace(/\B(?=(\d{3})+(?!\d))/g, ',');
  const cents = (minor % 100n).toString().padStart(2, '0');
  const symbol = CURRENCY_SYMBOLS[currency] || `${currency} `;
  return `${negative ? '-' : ''}${symbol}${whole}.${cents}`;
}

function formatNumber(value) {
  const numberValue = Number(value || 0);
  if (!Number.isFinite(numberValue)) return '0';
  return new Intl.NumberFormat('zh-CN').format(numberValue);
}

function formatRelative(iso, fallback = '—') {
  if (!iso) return fallback;
  const date = new Date(iso);
  if (Number.isNaN(date.getTime())) return fallback;
  const diff = Date.now() - date.getTime();
  if (diff < 45_000) return '刚刚';
  if (diff < 3_600_000) return `${Math.max(1, Math.round(diff / 60_000))} 分钟前`;
  if (diff < 86_400_000) return `${Math.max(1, Math.round(diff / 3_600_000))} 小时前`;
  if (diff < 172_800_000) return '昨天';
  if (diff < 604_800_000) return `${Math.round(diff / 86_400_000)} 天前`;
  return new Intl.DateTimeFormat('zh-CN', { year: 'numeric', month: '2-digit', day: '2-digit' }).format(date);
}

function formatDateTime(iso, fallback = '—') {
  if (!iso) return fallback;
  const date = new Date(iso);
  if (Number.isNaN(date.getTime())) return fallback;
  return new Intl.DateTimeFormat('zh-CN', { dateStyle: 'medium', timeStyle: 'short' }).format(date);
}

function formatDate(iso, fallback = '—') {
  if (!iso) return fallback;
  const date = new Date(iso);
  if (Number.isNaN(date.getTime())) return fallback;
  return new Intl.DateTimeFormat('zh-CN', { year: 'numeric', month: '2-digit', day: '2-digit' }).format(date);
}

function regionName(code) {
  if (!code) return '';
  const value = String(code).trim();
  if (value.length !== 2) return value;
  try {
    return new Intl.DisplayNames(['zh-CN'], { type: 'region' }).of(value.toUpperCase()) || value;
  } catch {
    return value;
  }
}

function initialsFor(name, email) {
  const source = String(name || email || '?').trim();
  if (/^[\u3400-\u9fff]/.test(source)) return source.slice(0, 1);
  const parts = source.split(/[\s._-]+/).filter(Boolean);
  if (parts.length >= 2) return `${parts[0][0]}${parts[1][0]}`.toUpperCase();
  return source.slice(0, 2).toUpperCase();
}

function avatarColor(seed) {
  const text = String(seed || '?');
  let hash = 0;
  for (let index = 0; index < text.length; index += 1) {
    hash = ((hash << 5) - hash + text.charCodeAt(index)) | 0;
  }
  return AVATAR_COLORS[Math.abs(hash) % AVATAR_COLORS.length];
}

function createAvatar(name, email, { size = '', seed = '' } = {}) {
  const node = el('span', {
    class: `avatar ${size}`.trim(),
    'aria-hidden': 'true',
    text: initialsFor(name, email)
  }, undefined);
  node.style.background = avatarColor(seed || email || name);
  return node;
}

/* ------------------------------------------------------------------ *
 * API + error mapping
 * ------------------------------------------------------------------ */

class ApiError extends Error {
  constructor(status, code, message, payload) {
    super(message);
    this.name = 'ApiError';
    this.status = status;
    this.code = code;
    this.payload = payload;
  }
}

const ERROR_TEXT = {
  invalid_credentials: '邮箱或密码错误',
  rate_limited: '尝试次数过多，请稍后再试',
  invalid_email: '邮箱格式不正确',
  invalid_password: '密码需要 10–200 位',
  already_configured: '控制台已经初始化',
  unauthorized: '登录已过期，请重新登录',
  supabase_not_configured: 'Supabase 未配置',
  supabase_unauthorized: 'Supabase 管理密钥无效',
  supabase_unreachable: '无法连接 Supabase',
  supabase_invalid_response: 'Supabase 返回异常',
  supabase_error: 'Supabase 同步失败',
  project_not_found: '项目不存在',
  user_not_found: '用户不存在',
  not_found: '请求的资源不存在',
  origin_not_allowed: '请求来源不被允许',
  missing_guard_header: '控制台请求校验失败',
  invalid_name: '项目名称需为 1–40 个字符',
  invalid_description: '项目描述最多 200 个字符',
  project_limit: '项目名称过长'
};

function messageForError(error, fallback = '操作失败，请稍后重试') {
  if (!error) return fallback;
  if (error.code && ERROR_TEXT[error.code]) return ERROR_TEXT[error.code];
  if (error.status === 401) return '登录已过期，请重新登录';
  return fallback;
}

async function api(path, { method = 'GET', body } = {}) {
  const headers = { Accept: 'application/json' };
  if (method !== 'GET' && method !== 'HEAD') headers['X-FinFlow-Admin'] = '1';
  if (body !== undefined) headers['Content-Type'] = 'application/json';

  let response;
  try {
    response = await fetch(path, {
      method,
      headers,
      credentials: 'same-origin',
      cache: 'no-store',
      body: body !== undefined ? JSON.stringify(body) : undefined
    });
  } catch {
    throw new ApiError(0, 'network_error', 'Network request failed');
  }

  const text = await response.text();
  let payload = null;
  if (text) {
    try {
      payload = JSON.parse(text);
    } catch {
      payload = null;
    }
  }

  if (!response.ok) {
    const error = new ApiError(
      response.status,
      payload?.error?.code || 'request_failed',
      payload?.error?.message || response.statusText,
      payload
    );
    const isCredentialRoute = path === '/api/admin/login' || path === '/api/admin/setup';
    if (response.status === 401 && state.admin && !isCredentialRoute) {
      handleUnauthorized();
    }
    throw error;
  }

  return payload;
}

function handleUnauthorized() {
  if (!state.admin) return;
  state.admin = null;
  closeOverlay();
  state.viewRequest += 1;
  renderLogin();
  toast('登录已过期，请重新登录', 'error');
}

/* ------------------------------------------------------------------ *
 * Boot + auth
 * ------------------------------------------------------------------ */

function authShell(panel, { focusSelector } = {}) {
  const brand = el('div', { class: 'auth-brand' },
    el('img', { class: 'auth-brand__icon', src: '/assets/app-icon.png', alt: '' }),
    el('h1', { class: 'auth-brand__name', text: 'FinFlow' }),
    el('p', { class: 'auth-brand__sub', text: 'Console' })
  );
  const shell = el('div', { class: 'auth-shell' },
    el('section', { class: 'auth-art', 'aria-hidden': 'true' },
      brand,
      el('img', { class: 'auth-watermark', src: '/assets/app-icon.png', alt: '' })
    ),
    el('main', { class: 'auth-main' },
      panel,
      makeThemeButton('auth-theme')
    )
  );
  document.getElementById('app').replaceChildren(shell);
  closeAllProjectMenus();
  requestAnimationFrame(() => {
    const target = focusSelector ? shell.querySelector(focusSelector) : null;
    if (target) target.focus({ preventScroll: true });
  });
}

function authPanel({ title, fields, submitLabel, onSubmit, error = null }) {
  const errorNode = el('div', { class: 'form-error', role: 'alert', hidden: !error, text: error || '' });
  const form = el('form', { class: 'auth-form', noValidate: true },
    fields,
    errorNode,
    el('button', { class: 'btn btn--primary btn--lg btn--block', type: 'submit' }, submitLabel)
  );
  form.addEventListener('submit', async (event) => {
    event.preventDefault();
    await onSubmit(form, errorNode, form.querySelector('button[type="submit"]'));
  });
  return el('section', { class: 'auth-panel' },
    el('h2', { text: title }),
    form
  );
}

function authField({ name, label, type = 'text', placeholder = '', autocomplete, value = '' }) {
  const id = `auth-${name}`;
  return el('div', { class: 'field' },
    el('label', { for: id, text: label }),
    el('input', {
      id,
      class: 'input',
      name,
      type,
      placeholder,
      autocomplete,
      autocapitalize: 'none',
      spellcheck: 'false',
      value
    }, undefined)
  );
}

function showFormError(errorNode, message) {
  if (!errorNode) return;
  errorNode.textContent = message || '';
  errorNode.hidden = !message;
}

function savedEmail() {
  try {
    return localStorage.getItem('finflow.console.email') || '';
  } catch {
    return '';
  }
}

function rememberEmail(email) {
  try {
    localStorage.setItem('finflow.console.email', email);
  } catch {
    // Ignore storage failures.
  }
}

function renderLogin({ error = null } = {}) {
  state.admin = null;
  const panel = authPanel({
    title: '登录',
    error,
    fields: [
      authField({ name: 'email', label: '邮箱', type: 'email', placeholder: 'you@example.com', autocomplete: 'username', value: savedEmail() }),
      authField({ name: 'password', label: '密码', type: 'password', placeholder: '输入密码', autocomplete: 'current-password' })
    ],
    submitLabel: '登录',
    onSubmit: async (form, errorNode, button) => {
      const email = form.elements.email.value.trim();
      const password = form.elements.password.value;
      showFormError(errorNode, '');
      if (!email || !password) {
        showFormError(errorNode, '请输入邮箱和密码');
        return;
      }
      setButtonLoading(button, true, '登录中');
      try {
        const result = await api('/api/admin/login', { method: 'POST', body: { email, password } });
        state.admin = result.admin;
        rememberEmail(email);
        await enterAfterAuthentication();
      } catch (requestError) {
        showFormError(errorNode, messageForError(requestError, '登录失败，请稍后重试'));
        setButtonLoading(button, false);
      }
    }
  });
  authShell(panel, { focusSelector: 'input[name="email"]' });
  updateThemeButtons();
}

function renderSetup({ error = null } = {}) {
  state.admin = null;
  const panel = authPanel({
    title: '创建管理员',
    error,
    fields: [
      authField({ name: 'email', label: '邮箱', type: 'email', placeholder: 'you@example.com', autocomplete: 'username', value: savedEmail() }),
      authField({ name: 'password', label: '密码', type: 'password', placeholder: '至少 10 位', autocomplete: 'new-password' }),
      authField({ name: 'confirm', label: '确认密码', type: 'password', placeholder: '再次输入密码', autocomplete: 'new-password' })
    ],
    submitLabel: '创建并进入',
    onSubmit: async (form, errorNode, button) => {
      const email = form.elements.email.value.trim();
      const password = form.elements.password.value;
      const confirm = form.elements.confirm.value;
      showFormError(errorNode, '');
      if (!email) {
        showFormError(errorNode, '请输入邮箱');
        return;
      }
      if (password.length < 10) {
        showFormError(errorNode, '密码至少 10 位');
        return;
      }
      if (password !== confirm) {
        showFormError(errorNode, '两次输入的密码不一致');
        return;
      }
      setButtonLoading(button, true, '创建中');
      try {
        const result = await api('/api/admin/setup', { method: 'POST', body: { email, password } });
        state.admin = result.admin;
        rememberEmail(email);
        await enterAfterAuthentication();
      } catch (requestError) {
        showFormError(errorNode, messageForError(requestError, '创建失败，请稍后重试'));
        setButtonLoading(button, false);
      }
    }
  });
  authShell(panel, { focusSelector: 'input[name="email"]' });
  updateThemeButtons();
}

async function enterAfterAuthentication() {
  try {
    await ensureInitialSync();
    await enterWorkspace();
    if (state.bootSyncError) {
      toast(state.bootSyncError, 'error');
      state.bootSyncError = null;
    }
  } catch (error) {
    if (error.status === 401) {
      state.admin = null;
      renderLogin();
      return;
    }
    state.admin = null;
    renderLogin({ error: messageForError(error, '无法进入控制台') });
  }
}

/* ------------------------------------------------------------------ *
 * Boot + workspace
 * ------------------------------------------------------------------ */

function readRoute() {
  const raw = (location.hash || '').replace(/^#\/?/, '').split('?')[0];
  return ROUTE_IDS.has(raw) ? raw : 'overview';
}

function navigate(route) {
  if (!ROUTE_IDS.has(route)) return;
  closeAllProjectMenus();
  if (state.route === route && location.hash === `#/${route}`) {
    window.scrollTo({ top: 0, behavior: 'smooth' });
    return;
  }
  location.hash = `#/${route}`;
}

function updateNavActive() {
  document.querySelectorAll('.nav-item[data-route], .mobile-nav__item[data-route]').forEach((item) => {
    const active = item.dataset.route === state.route;
    item.classList.toggle('is-active', active);
    if (active) item.setAttribute('aria-current', 'page');
    else item.removeAttribute('aria-current');
  });
}

function currentProject() {
  return state.project;
}

function buildNavButton(routeItem, mobile = false) {
  const button = el('button', {
    type: 'button',
    class: mobile ? 'mobile-nav__item' : 'nav-item',
    dataset: { route: routeItem.id },
    'aria-label': routeItem.label,
    onclick: () => navigate(routeItem.id)
  },
  icon(routeItem.icon),
  el('span', { class: mobile ? '' : 'nav-item__label', text: routeItem.label }),
  mobile ? null : el('span', { class: 'nav-item__dot' })
  );
  return button;
}

function projectAccentDot(accent) {
  const dot = el('span', { class: 'project-switch__dot' });
  dot.style.setProperty('--project-accent', accent || '#5AD9F5');
  return dot;
}

function buildProjectSwitcher() {
  const wrap = el('div', { class: 'project-switch-wrap' });
  const button = el('button', {
    type: 'button',
    class: 'project-switch',
    'aria-haspopup': 'menu',
    'aria-expanded': 'false',
    title: '切换项目'
  });
  const updateButton = () => {
    const project = currentProject();
    button.replaceChildren(
      projectAccentDot(project?.accent),
      el('span', { class: 'project-switch__name', text: project?.name || '未选择项目' }),
      icon('chevronDown', 'icon--sm chev')
    );
  };
  updateButton();

  const menu = el('div', { class: 'project-menu', role: 'menu', hidden: true },
    state.projects.map((project) => el('button', {
      type: 'button',
      class: 'project-menu__item',
      role: 'menuitemradio',
      'aria-checked': String(project.slug === currentProject()?.slug),
      'aria-current': project.slug === currentProject()?.slug ? 'true' : 'false',
      onclick: (event) => {
        event.stopPropagation();
        closeAllProjectMenus();
        if (project.slug !== currentProject()?.slug) selectProject(project);
      }
    },
    projectAccentDot(project.accent),
    el('span', { text: project.name }),
    project.slug === currentProject()?.slug ? icon('check', 'icon--sm') : null
    ))
  );

  const close = () => {
    menu.hidden = true;
    button.setAttribute('aria-expanded', 'false');
  };
  button.addEventListener('click', (event) => {
    event.stopPropagation();
    const opening = menu.hidden;
    closeAllProjectMenus();
    if (!opening) return;
    menu.hidden = false;
    button.setAttribute('aria-expanded', 'true');
    state.activeMenuClose = close;
    setTimeout(() => document.addEventListener('click', close, { once: true }), 0);
  });
  menu.addEventListener('click', (event) => event.stopPropagation());

  wrap.append(button, menu);
  return wrap;
}

function closeAllProjectMenus() {
  if (typeof state.activeMenuClose === 'function') {
    state.activeMenuClose();
    state.activeMenuClose = null;
  }
  document.querySelectorAll('.project-menu').forEach((menu) => {
    menu.hidden = true;
    menu.parentElement?.querySelector('.project-switch')?.setAttribute('aria-expanded', 'false');
  });
}

function syncBox() {
  return el('button', {
    type: 'button',
    class: 'sync-box',
    'data-sync-box': '',
    title: '同步 Supabase',
    onclick: () => performSync()
  },
  el('span', { class: 'sync-dot' }),
  el('span', { class: 'sync-box__text' },
    el('span', { class: 'sync-box__title', text: 'Supabase' }),
    el('span', { class: 'sync-box__sub', text: '等待同步' })
  ),
  icon('refresh', 'icon--sm')
  );
}

function renderWorkspaceShell() {
  const project = currentProject();
  const projectName = project?.name || 'Console';

  const brand = el('div', { class: 'brand-row' },
    el('img', { src: '/assets/app-icon.png', alt: '' }),
    el('div', { class: 'brand-row__text' },
      el('span', { class: 'brand-wordmark', text: 'FinFlow' }),
      el('span', { class: 'brand-caption', text: 'Console' })
    )
  );

  const nav = el('nav', { class: 'nav', 'aria-label': '主导航' },
    ROUTES.map((routeItem) => buildNavButton(routeItem))
  );

  const adminEmail = state.admin?.email || '';
  const foot = el('div', { class: 'sidebar__foot' },
    el('div', { class: 'admin-row' },
      createAvatar('', adminEmail, { size: 'avatar--sm', seed: adminEmail }),
      el('div', { class: 'admin-row__meta' },
        el('span', { class: 'admin-row__name', text: '管理员' }),
        el('span', { class: 'admin-row__mail', text: adminEmail, title: adminEmail })
      ),
      el('div', { class: 'admin-row__actions' },
        makeThemeButton(),
        iconButton('logout', '退出登录', handleLogout)
      )
    )
  );

  const sidebar = el('aside', { class: 'sidebar' },
    brand,
    buildProjectSwitcher(),
    nav,
    el('div', { class: 'sidebar__spacer' }),
    syncBox(),
    foot
  );

  const projectSuffix = projectName && projectName !== 'FinFlow' ? `· ${projectName}` : '';
  const topbar = el('header', { class: 'mobile-topbar' },
    el('div', { class: 'mobile-topbar__brand' },
      el('img', { src: '/assets/app-icon.png', alt: '' }),
      el('span', { text: 'FinFlow' }),
      projectSuffix ? el('span', { class: 'mobile-topbar__project', text: projectSuffix }) : null
    ),
    el('div', { class: 'mobile-topbar__spacer' }),
    makeThemeButton(),
    iconButton('logout', '退出登录', handleLogout)
  );

  const mobileNav = el('nav', { class: 'mobile-nav', 'aria-label': '主导航' },
    ROUTES.map((routeItem) => buildNavButton(routeItem, true))
  );

  const main = el('main', { class: 'main', id: 'page-root' });
  const workspace = el('div', { class: 'workspace' }, sidebar, topbar, main, mobileNav);
  document.getElementById('app').replaceChildren(workspace);
  closeAllProjectMenus();
  updateNavActive();
  updateThemeButtons();
  renderSyncStatuses();
}

async function boot() {
  applyTheme();
  updateThemeButtons();
  closeAllProjectMenus();
  try {
    state.status = await api('/api/admin/status');
  } catch (error) {
    if (error.status === 401) {
      renderLogin();
    } else {
      renderConnectionError(error);
    }
    return;
  }

  if (state.status.needsSetup) {
    renderSetup();
    return;
  }

  try {
    const session = await api('/api/admin/session');
    state.admin = session.admin;
    await enterAfterAuthentication();
  } catch (error) {
    if (error.status === 401) {
      state.admin = null;
      renderLogin();
    } else {
      state.admin = null;
      renderLogin({ error: messageForError(error, '无法连接控制台服务') });
    }
  }
}

function renderConnectionError(error) {
  const panel = el('section', { class: 'auth-panel' },
    el('h2', { text: '无法连接控制台' }),
    el('div', { class: 'form-error', role: 'alert', text: messageForError(error, '请确认本地管理员服务正在运行') })
  );
  authShell(panel);
  updateThemeButtons();
}

async function ensureInitialSync() {
  state.bootSyncError = null;
  try {
    const response = await api('/api/admin/sync');
    if (response?.supabase) {
      if (!state.status) state.status = {};
      state.status.supabase = response.supabase;
      state.sync = response.supabase;
    }
    const sync = response?.supabase;
    if (!sync?.configured) return;
    const lastAttempt = sync.lastAttemptAt ? Date.parse(sync.lastAttemptAt) : 0;
    if (!sync.lastSyncedAt || !Number.isFinite(lastAttempt) || Date.now() - lastAttempt > 30_000) {
      try {
        const result = await api('/api/admin/sync', { method: 'POST' });
        if (result?.supabase) {
          state.status.supabase = result.supabase;
          state.sync = result.supabase;
        }
      } catch (error) {
        if (error.status === 401) throw error;
        state.bootSyncError = messageForError(error, 'Supabase 同步失败');
      }
    }
  } catch (error) {
    if (error.status === 401) throw error;
    state.bootSyncError = messageForError(error, 'Supabase 同步失败');
  }
}

async function enterWorkspace() {
  const response = await api('/api/admin/projects');
  state.projects = response.projects || [];
  if (!state.projects.length) throw new Error('No projects in console');
  let saved = null;
  try {
    saved = localStorage.getItem('finflow.console.project');
  } catch {
    saved = null;
  }
  state.project = state.projects.find((project) => project.slug === saved) ||
    state.projects.find((project) => project.slug === 'finflow') ||
    state.projects[0];
  state.route = readRoute();
  if (!location.hash || !ROUTE_IDS.has((location.hash || '').replace(/^#\/?/, '').split('?')[0])) {
    history.replaceState(null, '', '#/overview');
    state.route = 'overview';
  }
  resetProjectData();
  renderWorkspaceShell();
  await loadRoute();
  updateThemeButtons();
}

function selectProject(project) {
  if (!project || project.slug === currentProject()?.slug) {
    if (project && state.route !== 'overview') {
      navigate('overview');
    }
    return;
  }
  closeOverlay();
  closeAllProjectMenus();
  state.project = project;
  try {
    localStorage.setItem('finflow.console.project', project.slug);
  } catch {
    // Ignore storage failures.
  }
  state.route = 'overview';
  if (location.hash !== '#/overview') history.pushState(null, '', '#/overview');
  resetProjectData();
  renderWorkspaceShell();
  updateNavActive();
  loadRoute();
}

async function handleLogout() {
  try {
    await api('/api/admin/logout', { method: 'POST' });
  } catch {
    // The local session is cleared regardless of network state.
  }
  state.admin = null;
  closeOverlay();
  closeAllProjectMenus();
  state.viewRequest += 1;
  resetProjectData();
  renderLogin();
}

/* ------------------------------------------------------------------ *
 * Sync status
 * ------------------------------------------------------------------ */

function currentSupabase() {
  return state.sync ||
    state.status?.supabase ||
    { configured: false, lastSyncedAt: null, lastAttemptAt: null, lastError: null, userCount: 0, accountCount: 0, syncing: false };
}

function applySyncStatus(supabase) {
  if (!supabase) return;
  state.sync = supabase;
  if (!state.status) state.status = {};
  state.status.supabase = supabase;
  renderSyncStatuses();
}

function renderSyncStatuses() {
  const box = document.querySelector('[data-sync-box]');
  if (!box) return;
  const sync = currentSupabase();
  const dot = box.querySelector('.sync-dot');
  const title = box.querySelector('.sync-box__title');
  const sub = box.querySelector('.sync-box__sub');
  let dotClass = 'sync-dot';
  let disabled = false;

  if (currentProject()?.sourceType !== 'supabase') {
    title.textContent = '项目数据源';
    sub.textContent = '待接入';
    dotClass += ' is-muted';
    disabled = true;
  } else if (!sync.configured) {
    title.textContent = 'Supabase';
    sub.textContent = '未配置';
    dotClass += ' is-muted';
    disabled = true;
  } else if (sync.syncing || state.syncInFlight) {
    title.textContent = 'Supabase';
    sub.textContent = '正在同步';
    box.classList.add('is-syncing');
    disabled = true;
  } else if (sync.lastError) {
    title.textContent = 'Supabase';
    sub.textContent = '同步失败 · 点击重试';
    dotClass += ' is-error';
  } else if (sync.lastSyncedAt) {
    title.textContent = 'Supabase';
    sub.textContent = `已同步 · ${formatRelative(sync.lastSyncedAt)}`;
  } else {
    title.textContent = 'Supabase';
    sub.textContent = '等待同步';
    dotClass += ' is-warning';
  }

  if (dot) dot.className = dotClass;
  box.disabled = disabled;
  box.classList.toggle('is-syncing', Boolean(sync.syncing || state.syncInFlight) && currentProject()?.sourceType === 'supabase');
  box.setAttribute('aria-label', disabled ? `${title.textContent} ${sub.textContent}` : '同步 Supabase');
}

async function performSync(options = {}) {
  if (currentProject()?.sourceType !== 'supabase') {
    toast('该项目尚未接入数据源', 'error');
    return;
  }
  const sync = currentSupabase();
  if (!sync.configured) {
    toast('Supabase 未配置', 'error');
    return;
  }
  if (state.syncInFlight) return;
  state.syncInFlight = true;
  if (options.iconButton) setIconButtonLoading(options.iconButton, true);
  if (options.textButton) setButtonLoading(options.textButton, true, '同步中');
  state.sync = { ...sync, syncing: true };
  renderSyncStatuses();
  let synced = false;
  try {
    const result = await api('/api/admin/sync', { method: 'POST' });
    if (result?.supabase) applySyncStatus(result.supabase);
    synced = true;
    toast('已同步');
  } catch (error) {
    if (error.status !== 401) {
      toast(messageForError(error, '同步失败'), 'error');
      try {
        const status = await api('/api/admin/sync');
        if (status?.supabase) applySyncStatus(status.supabase);
      } catch {
        // Keep the cached data and the last known state.
      }
    }
  } finally {
    state.syncInFlight = false;
    if (options.iconButton?.isConnected) setIconButtonLoading(options.iconButton, false);
    if (options.textButton?.isConnected) setButtonLoading(options.textButton, false);
    renderSyncStatuses();
  }
  if (!state.admin) return;
  if (synced) {
    await reloadCurrentRoute();
  }
}

async function reloadCurrentRoute() {
  if (!state.admin) return;
  if (state.route === 'overview') await loadOverview();
  else if (state.route === 'users') await loadUsersPage();
  else if (state.route === 'cards') await loadCardsPage();
  else if (state.route === 'projects') await loadProjectsPage();
}

/* ------------------------------------------------------------------ *
 * Shared page pieces
 * ------------------------------------------------------------------ */

function refreshButton() {
  return iconButton('refresh', '刷新', (event) => handleRefresh(event.currentTarget), { title: '刷新并同步' });
}

async function handleRefresh(button) {
  if (currentProject()?.sourceType !== 'supabase') {
    await reloadCurrentRoute();
    return;
  }
  if (!currentSupabase().configured) {
    toast('Supabase 未配置', 'error');
    await reloadCurrentRoute();
    return;
  }
  await performSync({ iconButton: button });
}

function pageHeader(title, { count = null, countNode = null, actions = [] } = {}) {
  const titleChildren = [el('h1', { text: title })];
  if (countNode) titleChildren.push(countNode);
  else if (count !== null && count !== undefined) titleChildren.push(el('span', { class: 'page-title__count', text: String(count) }));
  return el('header', { class: 'page-head' },
    el('div', { class: 'page-title' }, titleChildren),
    el('div', { class: 'page-actions' }, actions)
  );
}

function loadingBlock(text = '加载中') {
  return el('div', { class: 'loading-block' },
    el('img', { src: '/assets/app-icon.png', alt: '' }),
    el('span', { text })
  );
}

function loadingPage(title, actions = []) {
  return el('div', { class: 'page' },
    pageHeader(title, { actions }),
    el('div', { class: 'surface' }, loadingBlock())
  );
}

function errorPage(title, error, actions = []) {
  return el('div', { class: 'page' },
    pageHeader(title, { actions }),
    el('div', { class: 'surface' },
      el('div', { class: 'empty' },
        el('div', { class: 'empty__icon' }, icon('alert', 'icon--lg')),
        el('div', { class: 'empty__title', text: '加载失败' }),
        el('div', { class: 'empty__detail', text: messageForError(error, '请稍后重试') })
      )
    )
  );
}

function emptyBlock(title, detail = '') {
  return el('div', { class: 'empty' },
    el('div', { class: 'empty__icon' }, icon('folder', 'icon--lg')),
    el('div', { class: 'empty__title', text: title }),
    detail ? el('div', { class: 'empty__detail', text: detail }) : null
  );
}

function chip(text, tone = '', withDot = false) {
  return el('span', { class: `chip ${tone}`.trim() },
    withDot ? el('span', { class: 'chip__dot' }) : null,
    el('span', { text })
  );
}

function verifiedChip(verified) {
  return verified
    ? chip('已验证', 'chip--blue', true)
    : chip('待验证', 'chip--warning', true);
}

function miniUserRow(user) {
  return el('button', {
    type: 'button',
    class: 'mini-user',
    title: user.email || user.nickname || '',
    onclick: () => openUserDrawer(user.id)
  },
  createAvatar(user.nickname, user.email, { size: 'avatar--sm', seed: user.email || user.id }),
  el('div', { class: 'mini-user__meta' },
    el('div', { class: 'mini-user__name', text: user.nickname || user.email || '未命名用户' }),
    el('div', { class: 'mini-user__email', text: user.email || '—' })
  ),
  el('span', { class: 'mini-user__count', text: `${formatNumber(user.cardCount)} 张` }),
  icon('chevronRight', 'icon--sm')
  );
}

function countUpMoney(node, amount, currency) {
  if (!node) return;
  if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) return;
  const target = Number(amount);
  if (!Number.isFinite(target) || target === 0) return;
  const duration = 760;
  const start = performance.now();
  const frame = (now) => {
    const progress = Math.min(1, (now - start) / duration);
    const eased = 1 - Math.pow(1 - progress, 3);
    node.textContent = formatMoney((target * eased).toFixed(2), currency);
    if (progress < 1) requestAnimationFrame(frame);
    else node.textContent = formatMoney(String(amount), currency);
  };
  node.textContent = formatMoney('0', currency);
  requestAnimationFrame(frame);
}

/* ------------------------------------------------------------------ *
 * Overview
 * ------------------------------------------------------------------ */

async function loadOverview() {
  const token = ++state.viewRequest;
  const root = document.getElementById('page-root');
  if (!root) return;
  const actions = [refreshButton()];
  root.replaceChildren(loadingPage('总览', actions));
  try {
    const data = await api(`/api/admin/overview?project=${encodeURIComponent(currentProject().slug)}`);
    if (token !== state.viewRequest || state.route !== 'overview') return;
    applySyncStatus(data.supabase);
    const page = renderOverviewPage(data);
    root.replaceChildren(page);
    const amountNode = page.querySelector('[data-countup-amount]');
    if (amountNode) {
      const balances = data.stats.balancesByCurrency || [];
      if (balances.length === 1) countUpMoney(amountNode, balances[0].amount, balances[0].currency);
    }
  } catch (error) {
    if (token !== state.viewRequest || error.status === 401) return;
    root.replaceChildren(errorPage('总览', error, actions));
  }
}

function renderOverviewPage(data) {
  const project = data.project;
  const stats = data.stats;
  const balances = stats.balancesByCurrency || [];
  const sync = project.sourceType === 'supabase' ? data.supabase : null;

  const currencyChip = el('span', {
    class: 'hero__currency',
    text: balances.length > 1 ? '多币种' : (balances[0]?.currency || 'CNY')
  });

  let amountBlock;
  let currenciesBlock = null;
  if (balances.length === 1) {
    amountBlock = el('div', { class: 'hero__amount' },
      el('span', {
        'data-countup-amount': '',
        text: formatMoney(balances[0].amount, balances[0].currency)
      })
    );
  } else if (balances.length > 1) {
    amountBlock = el('div', { class: 'hero__amount' }, el('span', { text: '多币种' }));
    currenciesBlock = el('div', { class: 'hero__currencies' },
      balances.map((item) => el('span', { class: 'hero__currency-item' },
        el('span', { text: item.currency }),
        el('span', { text: formatMoney(item.amount, item.currency) })
      ))
    );
  } else {
    amountBlock = el('div', { class: 'hero__amount' },
      el('span', { text: formatMoney('0', 'CNY') })
    );
  }

  const hero = el('section', { class: 'hero', 'aria-label': '已同步资产' },
    el('img', { class: 'hero__watermark', src: '/assets/app-icon.png', alt: '' }),
    el('div', { class: 'hero__top' },
      el('span', { class: 'hero__label', text: '已同步资产' }),
      currencyChip
    ),
    amountBlock,
    currenciesBlock,
    el('div', { class: 'hero__bottom' },
      el('div', { class: 'hero__stat' },
        el('span', { class: 'hero__stat-label', text: '注册用户' }),
        el('span', { class: 'hero__stat-value', text: formatNumber(stats.totalUsers) })
      ),
      el('div', { class: 'hero__stat' },
        el('span', { class: 'hero__stat-label', text: '卡片 / 账户' }),
        el('span', { class: 'hero__stat-value', text: formatNumber(stats.cardCount) })
      ),
      el('div', { class: 'hero__stat' },
        el('span', { class: 'hero__stat-label', text: '最近同步' }),
        el('span', { class: 'hero__stat-value', text: sync?.lastSyncedAt ? formatRelative(sync.lastSyncedAt) : '—' })
      )
    )
  );

  const statCells = [
    { label: '已验证', value: stats.verifiedUsers },
    { label: '待验证', value: stats.unverifiedUsers },
    { label: '已同步账本', value: stats.syncedUsers },
    { label: '未同步账本', value: Math.max(0, stats.totalUsers - stats.syncedUsers) }
  ];
  const statStrip = el('section', { class: 'surface stat-strip', 'aria-label': '用户统计' },
    statCells.map((cell) => el('div', { class: 'stat' },
      el('span', { class: 'stat__label', text: cell.label }),
      el('span', { class: 'stat__value', text: formatNumber(cell.value) })
    ))
  );

  const recentUsersSurface = el('section', { class: 'surface' },
    el('div', { class: 'surface-head' },
      el('h2', { class: 'surface-title', text: '最近用户' }),
      el('button', {
        type: 'button',
        class: 'surface-link',
        text: '全部',
        onclick: () => navigate('users')
      })
    ),
    data.recentUsers.length
      ? el('div', { class: 'mini-list' }, data.recentUsers.map(miniUserRow))
      : emptyBlock('还没有用户')
  );

  let syncSurface;
  if (project.sourceType === 'supabase') {
    const supabase = data.supabase || {};
    const syncPanel = el('div', { class: 'sync-panel' },
      el('div', { class: 'sync-line' },
        el('span', { class: 'sync-line__label', text: '来源' }),
        el('span', { class: 'sync-line__value', text: 'Supabase Auth' })
      ),
      el('div', { class: 'sync-line' },
        el('span', { class: 'sync-line__label', text: '上次同步' }),
        el('span', { class: 'sync-line__value', text: formatRelative(supabase.lastSyncedAt) })
      ),
      el('div', { class: 'sync-line' },
        el('span', { class: 'sync-line__label', text: '数据' }),
        el('span', {
          class: 'sync-line__value',
          text: `${formatNumber(supabase.userCount || 0)} 位用户 · ${formatNumber(supabase.accountCount || 0)} 张卡片`
        })
      ),
      supabase.lastError ? el('div', { class: 'sync-panel__error', text: supabase.lastError }) : null,
      el('button', {
        type: 'button',
        class: 'btn btn--secondary btn--block',
        onclick: (event) => performSync({ textButton: event.currentTarget })
      }, icon('refresh'), el('span', { text: '立即同步' }))
    );
    syncSurface = el('section', { class: 'surface' },
      el('div', { class: 'surface-head' }, el('h2', { class: 'surface-title', text: 'Supabase' })),
      syncPanel
    );
  } else {
    syncSurface = el('section', { class: 'surface' },
      el('div', { class: 'surface-head' }, el('h2', { class: 'surface-title', text: '数据源' })),
      el('div', { class: 'sync-panel' },
        el('div', { class: 'sync-line' },
          el('span', { class: 'sync-line__label', text: '状态' }),
          el('span', { class: 'sync-line__value' }, chip('待接入', 'chip--outline', true))
        )
      )
    );
  }

  const overviewGrid = el('div', { class: 'overview-grid' }, recentUsersSurface, syncSurface);

  const children = [hero, statStrip, overviewGrid];

  if (data.recentAccounts.length) {
    const recentCards = el('section', { class: 'surface recent-cards' },
      el('div', { class: 'surface-head' },
        el('h2', { class: 'surface-title', text: '最近同步的卡片' }),
        el('button', {
          type: 'button',
          class: 'surface-link',
          text: '全部',
          onclick: () => navigate('cards')
        })
      ),
      el('div', { class: 'cards-grid' },
        data.recentAccounts.slice(0, 4).map((account, index) =>
          renderCardFace(account, {
            index,
            interactive: true,
            onclick: () => openUserDrawer(account.owner?.id)
          })
        )
      )
    );
    children.push(recentCards);
  }

  return el('div', { class: 'page' },
    pageHeader('总览', { actions: [refreshButton()] }),
    children
  );
}

/* ------------------------------------------------------------------ *
 * Users
 * ------------------------------------------------------------------ */

async function loadUsersPage() {
  const users = state.users;
  clearTimeout(users.searchTimer);
  const token = state.viewRequest + 1;
  state.viewRequest = token;
  const root = document.getElementById('page-root');
  if (!root) return;

  const countNode = el('span', {
    class: 'page-title__count',
    text: users.initialized ? String(users.total) : '…'
  });
  const page = el('div', { class: 'page' });
  const listContainer = el('div', { class: 'users-list-container' });
  const searchInput = el('input', {
    type: 'search',
    placeholder: '搜索邮箱或昵称',
    'aria-label': '搜索用户',
    value: users.query
  });
  const searchWrapper = el('div', { class: 'search toolbar__grow' }, icon('search'), searchInput);

  const filterOptions = [
    { id: 'all', label: '全部' },
    { id: 'verified', label: '已验证' },
    { id: 'unverified', label: '待验证' },
    { id: 'synced', label: '已同步' }
  ];
  const filterButtons = filterOptions.map((option) => el('button', {
    type: 'button',
    'aria-pressed': String(users.filter === option.id),
    text: option.label,
    onclick: (event) => {
      if (users.filter === option.id) return;
      users.filter = option.id;
      filterButtons.forEach((button) => button.setAttribute('aria-pressed', String(button === event.currentTarget)));
      fetchUsers({ append: false });
    }
  }));
  const segmented = el('div', { class: 'segmented', role: 'group', 'aria-label': '筛选用户' }, filterButtons);

  const sortSelect = el('select', { class: 'select', 'aria-label': '排序' },
    el('option', { value: 'recent', text: '最近活跃' }),
    el('option', { value: 'created', text: '注册时间' }),
    el('option', { value: 'email', text: '邮箱' }),
    el('option', { value: 'cards', text: '卡片数量' })
  );
  sortSelect.value = users.sort;
  sortSelect.addEventListener('change', () => {
    users.sort = sortSelect.value;
    fetchUsers({ append: false });
  });
  const sortWrap = el('div', { class: 'select-wrap' }, sortSelect, icon('chevronDown', 'icon--sm'));
  const toolbar = el('div', { class: 'toolbar' }, searchWrapper, segmented, sortWrap);

  page.append(
    pageHeader('用户', { countNode, actions: [refreshButton()] }),
    toolbar,
    listContainer
  );
  root.replaceChildren(page);

  async function fetchUsers({ append = false } = {}) {
    if (state.route !== 'users') return;
    const requestToken = ++users.token;
    if (append) users.loadMoreLoading = true;
    else users.loading = true;
    users.error = null;
    renderUsersList();
    const offset = append ? users.items.length : 0;
    const params = new URLSearchParams({
      project: currentProject().slug,
      q: users.query,
      filter: users.filter,
      sort: users.sort,
      limit: '100',
      offset: String(offset)
    });
    try {
      const data = await api(`/api/admin/users?${params.toString()}`);
      if (requestToken !== users.token) return;
      users.items = append ? [...users.items, ...data.users] : data.users;
      users.total = data.total;
      users.initialized = true;
      users.loading = false;
      users.loadMoreLoading = false;
      countNode.textContent = String(users.total);
      applySyncStatus(data.supabase);
      renderUsersList();
    } catch (error) {
      if (requestToken !== users.token) return;
      users.loading = false;
      users.loadMoreLoading = false;
      users.error = error;
      renderUsersList();
    }
  }

  function renderUsersList() {
    if (users.loading && !users.items.length) {
      listContainer.replaceChildren(userListSkeleton());
      return;
    }
    if (users.error && !users.items.length) {
      listContainer.replaceChildren(el('div', { class: 'surface' },
        el('div', { class: 'empty' },
          el('div', { class: 'empty__icon' }, icon('alert', 'icon--lg')),
          el('div', { class: 'empty__title', text: '加载失败' }),
          el('div', { class: 'empty__detail', text: messageForError(users.error) }),
          el('button', {
            type: 'button',
            class: 'btn btn--secondary btn--sm',
            text: '重试',
            onclick: () => fetchUsers({ append: false })
          })
        )
      ));
      return;
    }
    if (!users.items.length) {
      listContainer.replaceChildren(el('div', { class: 'surface' },
        emptyBlock(
          users.query || users.filter !== 'all' ? '没有匹配的用户' : '还没有用户',
          users.query || users.filter !== 'all' ? '' : 'Supabase 中的注册用户会出现在这里'
        )
      ));
      return;
    }
    const rows = users.items.map((user) => el('button', {
      type: 'button',
      class: 'user-row',
      onclick: () => openUserDrawer(user.id)
    },
    el('span', { class: 'user-row__cell' },
      createAvatar(user.nickname, user.email, { seed: user.email || user.id }),
      el('span', { class: 'user-row__meta' },
        el('span', { class: 'user-row__name', text: user.nickname || '未命名用户' }),
        el('span', { class: 'user-row__email', text: user.email || '—' })
      )
    ),
    el('span', { class: 'user-row__status' }, verifiedChip(user.verified)),
    el('span', { class: 'user-row__cards', text: `${formatNumber(user.cardCount)} 张` }),
    icon('chevronRight', 'user-row__chevron')
    ));
    const children = [el('div', { class: 'surface list-surface' }, rows)];
    if (users.items.length < users.total) {
      children.push(el('div', { class: 'list-footer' },
        el('button', {
          type: 'button',
          class: 'btn btn--ghost btn--sm',
          disabled: users.loadMoreLoading,
          onclick: () => fetchUsers({ append: true })
        }, users.loadMoreLoading ? spinner() : null, document.createTextNode(users.loadMoreLoading ? '加载中' : '加载更多'))
      ));
    }
    listContainer.replaceChildren(...children);
  }

  let searchTimer = null;
  searchInput.addEventListener('input', () => {
    users.query = searchInput.value;
    clearTimeout(searchTimer);
    clearTimeout(users.searchTimer);
    searchTimer = setTimeout(() => {
      fetchUsers({ append: false });
    }, 260);
    users.searchTimer = searchTimer;
  });

  await fetchUsers({ append: false });
  if (token !== state.viewRequest) return;
}

function userListSkeleton() {
  return el('div', { class: 'surface list-surface user-list-loading' },
    Array.from({ length: 5 }, () => el('div', { class: 'user-list-loading__row' },
      el('div', { class: 'skeleton skeleton--circle', style: { width: '38px', height: '38px', flex: 'none' } }),
      el('div', { class: 'user-list-loading__lines' },
        el('div', { class: 'skeleton skeleton--line', style: { width: '32%' } }),
        el('div', { class: 'skeleton skeleton--line', style: { width: '48%', height: '9px' } })
      ),
      el('div', { class: 'skeleton skeleton--line', style: { width: '58px', height: '22px', borderRadius: '999px' } }),
      el('div', { class: 'skeleton skeleton--line', style: { width: '42px' } })
    ))
  );
}

/* ------------------------------------------------------------------ *
 * Cards
 * ------------------------------------------------------------------ */

async function loadCardsPage() {
  const cards = state.cards;
  clearTimeout(cards.searchTimer);
  state.viewRequest += 1;
  const root = document.getElementById('page-root');
  if (!root) return;

  const countNode = el('span', {
    class: 'page-title__count',
    text: cards.initialized ? String(cards.items.length) : '…'
  });
  const searchInput = el('input', {
    type: 'search',
    placeholder: '搜索卡片、发卡行或用户',
    'aria-label': '搜索卡片',
    value: cards.query
  });
  const searchWrapper = el('div', { class: 'search toolbar__grow' }, icon('search'), searchInput);
  const listContainer = el('div', { class: 'cards-list-container' });
  const page = el('div', { class: 'page' },
    pageHeader('卡片', { countNode, actions: [refreshButton()] }),
    el('div', { class: 'toolbar' }, searchWrapper),
    listContainer
  );
  root.replaceChildren(page);

  async function fetchCards() {
    if (state.route !== 'cards') return;
    const requestToken = ++cards.token;
    cards.loading = true;
    cards.error = null;
    renderCardsList();
    const params = new URLSearchParams({ project: currentProject().slug, q: cards.query });
    try {
      const data = await api(`/api/admin/cards?${params.toString()}`);
      if (requestToken !== cards.token) return;
      cards.items = data.cards;
      cards.initialized = true;
      cards.loading = false;
      countNode.textContent = String(cards.items.length);
      applySyncStatus(data.supabase);
      renderCardsList();
    } catch (error) {
      if (requestToken !== cards.token) return;
      cards.loading = false;
      cards.error = error;
      renderCardsList();
    }
  }

  function renderCardsList() {
    if (cards.loading && !cards.items.length) {
      listContainer.replaceChildren(el('div', { class: 'cards-grid' },
        Array.from({ length: 3 }, () => el('div', {
          class: 'skeleton',
          style: { aspectRatio: '1.585', borderRadius: '24px' }
        }))
      ));
      return;
    }
    if (cards.error && !cards.items.length) {
      listContainer.replaceChildren(el('div', { class: 'surface' },
        el('div', { class: 'empty' },
          el('div', { class: 'empty__icon' }, icon('alert', 'icon--lg')),
          el('div', { class: 'empty__title', text: '加载失败' }),
          el('div', { class: 'empty__detail', text: messageForError(cards.error) }),
          el('button', {
            type: 'button',
            class: 'btn btn--secondary btn--sm',
            text: '重试',
            onclick: () => fetchCards()
          })
        )
      ));
      return;
    }
    if (!cards.items.length) {
      listContainer.replaceChildren(el('div', { class: 'surface' },
        emptyBlock(
          cards.query ? '没有匹配的卡片' : '还没有卡片',
          cards.query ? '' : 'App 同步后会按用户显示在这里'
        )
      ));
      return;
    }

    const groups = new Map();
    for (const account of cards.items) {
      const owner = account.owner || { id: account.userId, email: '', nickname: '未知用户', cardCount: 0 };
      if (!groups.has(owner.id)) groups.set(owner.id, { owner, accounts: [] });
      groups.get(owner.id).accounts.push(account);
    }

    const groupNodes = [...groups.values()].map((group, groupIndex) => {
      const owner = group.owner;
      return el('section', { class: 'card-group' },
        el('button', {
          type: 'button',
          class: 'card-group__head',
          onclick: () => openUserDrawer(owner.id)
        },
        createAvatar(owner.nickname, owner.email, { size: 'avatar--sm', seed: owner.email || owner.id }),
        el('span', { class: 'card-group__meta' },
          el('span', { class: 'card-group__name', text: owner.nickname || '未命名用户' }),
          el('span', { class: 'card-group__email', text: owner.email || '—' })
        ),
        el('span', { class: 'card-group__count', text: `${formatNumber(group.accounts.length)} 张` }),
        icon('chevronRight', 'icon--sm')
        ),
        el('div', { class: 'cards-grid' },
          group.accounts.map((account, index) =>
            renderCardFace(account, {
              index: groupIndex * 2 + index,
              interactive: true,
              onclick: () => openUserDrawer(owner.id)
            })
          )
        )
      );
    });
    listContainer.replaceChildren(...groupNodes);
  }

  let searchTimer = null;
  searchInput.addEventListener('input', () => {
    cards.query = searchInput.value;
    clearTimeout(searchTimer);
    clearTimeout(cards.searchTimer);
    searchTimer = setTimeout(() => {
      fetchCards();
    }, 260);
    cards.searchTimer = searchTimer;
  });

  await fetchCards();
}

function renderCardFace(account, { index = 0, interactive = false, onclick = null } = {}) {
  const themeId = account.themeId && THEME_ASSETS[account.themeId] ? account.themeId : 'graphite-facets';
  const lightArt = LIGHT_ART_THEMES.has(themeId);
  const currency = account.currency || 'CNY';
  const balanceText = formatMoney(account.balance, currency);
  const issuerName = account.issuerName || account.name || account.typeLabel || '账户';
  const issuerCode = account.issuerCode || '';
  const network = NETWORK_ASSETS[account.network] || null;
  const lastFour = account.lastFour ? String(account.lastFour).slice(-4) : '';
  const primaryBottom = lastFour ? `•••• ${lastFour}` : (account.name || '');
  const secondaryBottom = lastFour ? account.name : '';

  const mark = el('span', { class: 'issuer__mark' });
  const logo = account.issuerLogo ? String(account.issuerLogo) : '';
  if (logo && /^BankLogo_[A-Za-z0-9_-]+$/.test(logo)) {
    mark.appendChild(el('img', {
      src: `/assets/banks/${logo}.svg`,
      alt: '',
      onerror: () => {
        mark.replaceChildren(document.createTextNode((issuerCode || issuerName || '?').slice(0, 1).toUpperCase()));
      }
    }));
  } else {
    mark.textContent = (issuerCode || issuerName || '?').slice(0, 1).toUpperCase();
  }

  const networkNode = network
    ? (network.template
      ? (() => {
        const mask = el('span', {
          class: 'bank-card__network bank-card__network--template',
          role: 'img',
          'aria-label': network.label
        });
        mask.style.setProperty('-webkit-mask-image', `url("/assets/networks/${network.file}")`);
        mask.style.setProperty('mask-image', `url("/assets/networks/${network.file}")`);
        return mask;
      })()
      : el('img', {
        class: 'bank-card__network',
        src: `/assets/networks/${network.file}`,
        alt: network.label
      }))
    : null;

  const card = el('article', {
    class: `bank-card${lightArt ? ' is-light-art' : ''}`,
    'aria-label': `${issuerName} ${account.typeLabel || ''} ${balanceText}`
  },
  el('div', {
    class: 'bank-card__art',
    style: { backgroundImage: `url("${THEME_ASSETS[themeId]}")` }
  }),
  el('div', { class: 'bank-card__scrim' }),
  el('div', { class: 'bank-card__content' },
    el('div', { class: 'bank-card__top' },
      el('div', { class: 'issuer' },
        mark,
        el('div', { class: 'issuer__meta' },
          el('div', { class: 'issuer__name', text: issuerName }),
          issuerCode ? el('div', { class: 'issuer__code', text: issuerCode }) : null
        )
      ),
      el('div', { class: 'card-type', text: `${account.typeLabel || '账户'} · ${currency}` })
    ),
    el('div', { class: 'bank-card__middle' },
      el('div', { class: 'bank-card__balance', text: balanceText })
    ),
    el('div', { class: 'bank-card__bottom' },
      el('div', { class: 'bank-card__tail-wrap' },
        el('div', { class: 'bank-card__tail', text: primaryBottom }),
        secondaryBottom ? el('div', { class: 'bank-card__account', text: secondaryBottom }) : null
      ),
      networkNode
    )
  )
  );

  const wrapper = interactive
    ? el('button', { type: 'button', class: 'card-button card-enter', onclick }, card)
    : el('div', { class: 'card-enter' }, card);
  wrapper.style.setProperty('--i', String(index));
  return wrapper;
}

/* ------------------------------------------------------------------ *
 * Projects
 * ------------------------------------------------------------------ */

async function loadProjectsPage() {
  const token = ++state.viewRequest;
  const root = document.getElementById('page-root');
  if (!root) return;
  const actions = [refreshButton()];
  root.replaceChildren(loadingPage('项目', actions));
  try {
    const response = await api('/api/admin/projects');
    if (token !== state.viewRequest || state.route !== 'projects') return;
    state.projects = response.projects || [];
    if (state.project) {
      const refreshed = state.projects.find((project) => project.slug === state.project.slug);
      if (refreshed) state.project = refreshed;
    }
    renderWorkspaceShell();
    updateNavActive();
    const count = state.projects.length;
    const addButton = el('button', {
      type: 'button',
      class: 'btn btn--secondary',
      onclick: openProjectDialog
    }, icon('plus'), el('span', { text: '添加项目' }));
    const grid = el('div', { class: 'projects-grid' },
      state.projects.map((project) => renderProjectRow(project))
    );
    const page = el('div', { class: 'page' },
      pageHeader('项目', { count, actions: [refreshButton(), addButton] }),
      count
        ? grid
        : el('div', { class: 'surface' }, emptyBlock('还没有项目'))
    );
    document.getElementById('page-root').replaceChildren(page);
  } catch (error) {
    if (token !== state.viewRequest || error.status === 401) return;
    root.replaceChildren(errorPage('项目', error, actions));
  }
}

function renderProjectRow(project) {
  const active = project.slug === currentProject()?.slug;
  const iconNode = project.slug === 'finflow'
    ? el('div', { class: 'project-icon' }, el('img', { src: '/assets/app-icon.png', alt: '' }))
    : (() => {
      const node = el('div', { class: 'project-icon', text: (project.name || '?').slice(0, 1).toUpperCase() });
      node.style.background = '#0B0D12';
      node.style.color = project.accent || '#5AD9F5';
      return node;
    })();
  const sourceChip = project.sourceType === 'supabase'
    ? chip('Supabase Auth', 'chip--blue', true)
    : chip('待接入', 'chip--outline', true);
  return el('article', { class: 'project-row', 'data-active': String(active) },
    iconNode,
    el('div', { class: 'project-main' },
      el('div', { class: 'project-name-line' },
        el('span', { class: 'project-name', text: project.name }),
        active ? chip('当前', 'chip--gold') : null,
        sourceChip
      ),
      project.description ? el('div', { class: 'project-desc', text: project.description }) : null,
      el('div', { class: 'project-metrics' },
        el('span', { text: `${formatNumber(project.userCount || 0)} 位用户` }),
        el('span', { text: `${formatNumber(project.cardCount || 0)} 张卡片` })
      )
    ),
    el('div', { class: 'project-actions' },
      el('button', {
        type: 'button',
        class: 'btn btn--secondary btn--sm',
        onclick: () => selectProject(project)
      }, icon('arrowUpRight', 'icon--sm'), el('span', { text: active ? '查看' : '进入' }))
    )
  );
}

function openProjectDialog() {
  closeAllProjectMenus();
  const errorNode = el('div', { class: 'form-error', role: 'alert', hidden: true });
  const nameInput = el('input', {
    class: 'input',
    name: 'name',
    type: 'text',
    placeholder: '项目名称',
    autocomplete: 'off',
    'data-autofocus': ''
  });
  const descriptionInput = el('textarea', {
    class: 'textarea',
    name: 'description',
    placeholder: '项目描述（可选）',
    maxlength: '200'
  });
  let accent = PROJECT_ACCENTS[0];
  const swatches = el('div', { class: 'swatches', role: 'radiogroup', 'aria-label': '项目颜色' });
  const swatchButtons = PROJECT_ACCENTS.map((color) => el('button', {
    type: 'button',
    class: 'swatch',
    role: 'radio',
    'aria-checked': String(color === accent),
    'aria-label': color,
    title: color,
    style: { background: color },
    onclick: (event) => {
      accent = color;
      swatchButtons.forEach((button) => button.setAttribute('aria-checked', String(button === event.currentTarget)));
    }
  }));
  swatches.append(...swatchButtons);

  const form = el('form', { class: 'dialog__form', noValidate: true },
    el('div', { class: 'field' }, el('label', { for: 'project-name', text: '名称' }), nameInput),
    el('div', { class: 'field' }, el('label', { for: 'project-description', text: '描述' }), descriptionInput),
    el('div', { class: 'field' }, el('label', { text: '颜色' }), swatches),
    errorNode,
    el('div', { class: 'dialog__actions' },
      el('button', { type: 'button', class: 'btn btn--ghost', text: '取消', onclick: closeOverlay }),
      el('button', { type: 'submit', class: 'btn btn--primary', text: '添加' })
    )
  );
  nameInput.id = 'project-name';
  descriptionInput.id = 'project-description';

  form.addEventListener('submit', async (event) => {
    event.preventDefault();
    const name = nameInput.value.trim();
    const description = descriptionInput.value.trim();
    showFormError(errorNode, '');
    if (!name) {
      showFormError(errorNode, '请输入项目名称');
      nameInput.focus();
      return;
    }
    const button = form.querySelector('button[type="submit"]');
    setButtonLoading(button, true, '添加中');
    try {
      await api('/api/admin/projects', { method: 'POST', body: { name, description, accent } });
      closeOverlay();
      const response = await api('/api/admin/projects');
      state.projects = response.projects || [];
      renderWorkspaceShell();
      updateNavActive();
      await loadProjectsPage();
      toast('项目已添加');
    } catch (error) {
      showFormError(errorNode, messageForError(error, '添加失败，请稍后重试'));
      setButtonLoading(button, false);
    }
  });

  const dialog = el('section', { class: 'dialog', role: 'dialog', 'aria-modal': 'true', 'aria-labelledby': 'project-dialog-title' },
    el('div', { class: 'dialog__head' },
      el('h3', { id: 'project-dialog-title', text: '添加项目' }),
      iconButton('x', '关闭', closeOverlay, { className: 'dialog__close', title: '关闭' })
    ),
    form
  );
  openOverlayPanel(dialog, { focusSelector: 'input[name="name"]' });
}

/* ------------------------------------------------------------------ *
 * Overlay: user drawer + dialog
 * ------------------------------------------------------------------ */

function closeOverlay() {
  const root = document.getElementById('overlay-root');
  if (!root) return;
  root.replaceChildren();
  document.body.classList.remove('is-overlay-open');
  if (state.overlayKeydown) {
    document.removeEventListener('keydown', state.overlayKeydown);
    state.overlayKeydown = null;
  }
  const previous = state.overlayPreviousFocus;
  state.overlayPreviousFocus = null;
  if (previous?.isConnected) {
    try {
      previous.focus({ preventScroll: true });
    } catch {
      // Ignore focus restoration failures.
    }
  }
}

function trapOverlayFocus(event) {
  if (event.key !== 'Tab') return;
  const root = document.getElementById('overlay-root');
  if (!root) return;
  const focusables = root.querySelectorAll(
    'button:not([disabled]), [href], input:not([disabled]), select:not([disabled]), textarea:not([disabled]), [tabindex]:not([tabindex="-1"])'
  );
  if (!focusables.length) return;
  const first = focusables[0];
  const last = focusables[focusables.length - 1];
  if (event.shiftKey && document.activeElement === first) {
    event.preventDefault();
    last.focus();
  } else if (!event.shiftKey && document.activeElement === last) {
    event.preventDefault();
    first.focus();
  }
}

function openOverlayPanel(panel, { focusSelector } = {}) {
  closeOverlay();
  state.overlayPreviousFocus = document.activeElement;
  const root = document.getElementById('overlay-root');
  const scrim = el('div', { class: 'scrim', onclick: closeOverlay });
  root.append(scrim, panel);
  document.body.classList.add('is-overlay-open');
  state.overlayKeydown = (event) => {
    if (event.key === 'Escape') {
      event.preventDefault();
      closeOverlay();
    } else {
      trapOverlayFocus(event);
    }
  };
  document.addEventListener('keydown', state.overlayKeydown);
  requestAnimationFrame(() => {
    const target = focusSelector
      ? panel.querySelector(focusSelector)
      : panel.querySelector('[data-autofocus]');
    target?.focus({ preventScroll: true });
  });
}

function openUserDrawer(userId) {
  if (!userId) return;
  closeAllProjectMenus();
  closeOverlay();
  const body = el('div', { class: 'sheet__body' }, loadingBlock());
  const closeButton = iconButton('x', '关闭', closeOverlay, { className: 'sheet__close', title: '关闭' });
  closeButton.dataset.autofocus = '';
  const sheet = el('aside', {
    class: 'sheet',
    role: 'dialog',
    'aria-modal': 'true',
    'aria-label': '用户详情'
  },
  el('div', { class: 'sheet__header' },
    el('span', { class: 'sheet__label', text: '用户' }),
    closeButton
  ),
  body
  );
  openOverlayPanel(sheet, { focusSelector: '.sheet__close' });

  (async () => {
    try {
      const data = await api(`/api/admin/users/${encodeURIComponent(userId)}?project=${encodeURIComponent(currentProject().slug)}`);
      if (!sheet.isConnected) return;
      applySyncStatus(data.supabase);
      body.replaceChildren(renderUserDetail(data.user));
    } catch (error) {
      if (!sheet.isConnected) return;
      body.replaceChildren(el('div', { class: 'empty' },
        el('div', { class: 'empty__icon' }, icon('alert', 'icon--lg')),
        el('div', { class: 'empty__title', text: '加载失败' }),
        el('div', { class: 'empty__detail', text: messageForError(error, '请稍后重试') })
      ));
    }
  })();
}

function detailItem(label, value, { wide = false } = {}) {
  if (value === null || value === undefined || value === '') return null;
  return el('div', { class: `detail-item${wide ? ' detail-item--wide' : ''}` },
    el('div', { class: 'detail-item__label', text: label }),
    el('div', { class: 'detail-item__value', text: String(value) })
  );
}

function renderUserDetail(user) {
  const profile = user.profile || {};
  const region = [regionName(profile.country), profile.city].filter(Boolean).join(' · ');
  const details = [
    detailItem('地区', region),
    detailItem('生日', profile.birthday),
    detailItem('时区', profile.timezone),
    detailItem('简介', profile.bio, { wide: true }),
    detailItem('注册时间', formatDateTime(user.createdAt)),
    detailItem('最近登录', user.lastSignInAt ? formatDateTime(user.lastSignInAt) : '从未登录'),
    detailItem('账本同步', user.hasLedger ? `已同步 · ${formatRelative(user.ledgerSyncedAt)}` : '未同步'),
    detailItem('用户 ID', user.id, { wide: true })
  ].filter(Boolean);

  const chips = [verifiedChip(user.verified)];
  chips.push(user.hasLedger ? chip('已同步账本', 'chip--blue') : chip('未同步账本', 'chip--outline'));
  chips.push(chip('Supabase Auth', 'chip--outline'));

  const profileBlock = el('div', { class: 'profile-block' },
    createAvatar(user.nickname, user.email, { size: 'avatar--lg', seed: user.email || user.id }),
    el('div', { class: 'profile-block__meta' },
      el('div', { class: 'profile-block__name' },
        el('span', { text: user.nickname || '未命名用户' })
      ),
      el('div', { class: 'profile-block__email', text: user.email || '—' }),
      el('div', { class: 'profile-chips' }, chips)
    )
  );

  const section = el('div', { class: 'section-head' },
    el('h3', { text: '卡片 / 账户' }),
    el('span', { class: 'section-head__count', text: String(user.accounts.length) })
  );

  const cards = user.accounts.length
    ? el('div', { class: 'cards-grid card-grid--sheet' },
      user.accounts.map((account, index) => renderCardFace(account, { index, interactive: false }))
    )
    : el('div', { class: 'empty' },
      el('div', { class: 'empty__icon' }, icon('cards', 'icon--lg')),
      el('div', { class: 'empty__title', text: '尚未同步卡片' }),
      el('div', { class: 'empty__detail', text: '在 App 中登录并打开后会自动同步到这里' })
    );

  return el('div', null,
    profileBlock,
    el('div', { class: 'detail-grid' }, details),
    section,
    cards
  );
}

/* ------------------------------------------------------------------ *
 * Event wiring + start
 * ------------------------------------------------------------------ */

window.addEventListener('hashchange', () => {
  if (!state.admin) return;
  state.route = readRoute();
  closeOverlay();
  closeAllProjectMenus();
  updateNavActive();
  loadRoute();
});

function loadRoute() {
  clearTimeout(state.users.searchTimer);
  clearTimeout(state.cards.searchTimer);
  if (state.route === 'overview') return loadOverview();
  if (state.route === 'users') return loadUsersPage();
  if (state.route === 'cards') return loadCardsPage();
  if (state.route === 'projects') return loadProjectsPage();
  return Promise.resolve();
}

window.addEventListener('pageshow', (event) => {
  if (event.persisted && !state.admin) boot();
});

boot();
