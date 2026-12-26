// Extracts the iOS CardIssuerRegistry into admin/src/data/issuers.json.
// Run from the repository root: node admin/scripts/extract_issuers.mjs
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const source = path.resolve(here, '../../FinFlow/Data/CardIssuerRegistry.swift');
const target = path.resolve(here, '../src/data/issuers.json');
const src = fs.readFileSync(source, 'utf8');
const rx = /CardIssuer\(\s*id:\s*"([^"]+)",\s*nameZh:\s*"([^"]*)",\s*nameLocal:\s*"([^"]*)",\s*displayCode:\s*"([^"]*)",\s*region:\s*"([^"]*)",\s*suggestedCardTheme:\s*"([^"]*)",\s*defaultThemeID:\s*"([^"]*)",\s*logoAssetName:\s*(?:"([^"]*)"|nil)/gs;
const items = [];
let match;
while ((match = rx.exec(src))) {
  items.push({
    id: match[1],
    nameZh: match[2],
    nameLocal: match[3],
    displayCode: match[4],
    region: match[5],
    defaultThemeID: match[7],
    logoAssetName: match[8] || null
  });
}
if (items.length === 0) throw new Error('No issuers found');
fs.mkdirSync(path.dirname(target), { recursive: true });
fs.writeFileSync(target, `${JSON.stringify(items, null, 2)}\n`, 'utf8');
console.log(`Extracted ${items.length} issuers`);
