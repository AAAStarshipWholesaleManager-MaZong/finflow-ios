#!/usr/bin/env node
// Builds preview/icons.js from lucide-static. The generated file is checked in so the
// design QA preview opens offline without node_modules.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const source = path.join(__dirname, '.tools', 'node_modules', 'lucide-static', 'icons');

const mapping = {
  house: 'house',
  receipt: 'receipt-text',
  'chart-pie': 'chart-pie',
  user: 'user-round',
  plus: 'plus',
  bell: 'bell',
  eye: 'eye',
  'eye-off': 'eye-off',
  'arrow-up-right': 'arrow-up-right',
  'arrow-down-left': 'arrow-down-left',
  'arrow-left-right': 'arrow-left-right',
  'chevron-right': 'chevron-right',
  'chevron-left': 'chevron-left',
  'chevrons-up-down': 'chevrons-up-down',
  card: 'credit-card',
  message: 'message-circle',
  yen: 'badge-japanese-yen',
  banknote: 'banknote',
  utensils: 'utensils',
  tram: 'tram-front',
  bag: 'shopping-bag',
  basket: 'shopping-basket',
  gamepad: 'gamepad-2',
  medical: 'briefcase-medical',
  book: 'book-open',
  laptop: 'laptop',
  plane: 'plane',
  gift: 'gift',
  ellipsis: 'circle-ellipsis',
  briefcase: 'briefcase',
  calendar: 'calendar-days',
  clock: 'clock',
  'image-plus': 'image-plus',
  x: 'x',
  check: 'check',
  lock: 'lock',
  leaf: 'leaf',
  'chart-column': 'chart-column',
  'arrow-down-right': 'arrow-down-right',
  wallet: 'wallet-minimal',
  landmark: 'landmark',
  tag: 'tag',
  'circle-user': 'circle-user-round',
  wifi: 'wifi',
  'battery-full': 'battery-full',
  signal: 'signal',
  'pencil-line': 'pencil-line',
  'circle-check': 'circle-check'
};

const symbols = [];
for (const [name, file] of Object.entries(mapping)) {
  const filePath = path.join(source, `${file}.svg`);
  if (!fs.existsSync(filePath)) {
    console.warn(`missing icon: ${file}`);
    continue;
  }
  const raw = fs.readFileSync(filePath, 'utf8');
  const inner = raw
    .replace(/<!--[\s\S]*?-->/g, '')
    .replace(/^[\s\S]*?<svg[^>]*>/, '')
    .replace(/<\/svg>[\s\S]*$/, '')
    .replace(/\sclass="[^"]*"/g, '')
    .trim();
  symbols.push(`<symbol id="i-${name}" viewBox="0 0 24 24">${inner}</symbol>`);
}

const output = `window.FINFLOW_ICONS = ${JSON.stringify(symbols.join(''))};\n`;
fs.writeFileSync(path.join(__dirname, 'icons.js'), output);
console.log(`wrote icons.js with ${symbols.length} icons`);
