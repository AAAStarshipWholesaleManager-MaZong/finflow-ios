import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const issuers = JSON.parse(fs.readFileSync(path.join(here, 'data', 'issuers.json'), 'utf8'));
const byId = new Map(issuers.map((issuer) => [issuer.id, issuer]));

export const TYPE_LABELS = {
  cash: '现金',
  debitCard: '储蓄卡',
  bankCard: '银行卡',
  wechat: '微信支付',
  alipay: '支付宝',
  paypal: 'PayPal',
  creditCard: '信用卡',
  investment: '投资账户',
  custom: '自定义账户'
};

const TYPE_THEME = {
  creditCard: 'obsidian-premium',
  alipay: 'cobalt-orbit',
  wechat: 'emerald-architecture',
  paypal: 'deep-ocean-geometric',
  cash: 'titanium-platinum',
  investment: 'graphite-facets',
  debitCard: 'cobalt-orbit',
  bankCard: 'cobalt-orbit',
  custom: 'cobalt-orbit'
};

const THEME_IDS = new Set([
  'obsidian-premium', 'deep-ocean-geometric', 'cobalt-orbit', 'titanium-platinum',
  'emerald-architecture', 'pearl-linework', 'polyhedral-signature', 'graphite-facets',
  'heritage-red'
]);

export function resolveIssuer(id) {
  if (!id) return null;
  return byId.get(String(id)) ?? null;
}

export function themeForAccount(account) {
  const issuer = resolveIssuer(account.issuerId);
  if (account.themeId && THEME_IDS.has(account.themeId)) return account.themeId;
  if (issuer?.defaultThemeID && THEME_IDS.has(issuer.defaultThemeID)) return issuer.defaultThemeID;
  return TYPE_THEME[account.typeRaw] ?? 'graphite-facets';
}

export function enrichAccount(account) {
  const issuer = resolveIssuer(account.issuerId);
  const typeRaw = account.typeRaw || 'custom';
  const issuerName = account.issuerName || issuer?.nameZh || issuer?.nameLocal ||
    account.customIssuerName || account.name || TYPE_LABELS[typeRaw] || '账户';
  const network = (account.networkRaw || '').toLowerCase();
  return {
    ...account,
    typeLabel: TYPE_LABELS[typeRaw] ?? TYPE_LABELS.custom,
    issuerName,
    issuerLogo: issuer?.logoAssetName ?? null,
    issuerCode: issuer?.displayCode ?? null,
    themeId: themeForAccount(account),
    network: network || null
  };
}
