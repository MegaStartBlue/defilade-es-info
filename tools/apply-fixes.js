// Applies fixes.txt to the improved version only. Refuses to write if any placeholder differs.
const fs = require('fs');
const FILE = require('path').join(__dirname, '../mod/defilade_zh/messages_es.json');
const catalog = JSON.parse(fs.readFileSync(FILE, 'utf8'));
const ui = catalog.ui;
const PLACEHOLDER = /%%|%[-+0-9.]*[sdf]|\{\w+\}/g;
const placeholders = s => (s.match(PLACEHOLDER) || []).join(' ');
const body = key => key.replace(/^.*\x04/, '');
const upper = s => {
  const kept = s.match(PLACEHOLDER) || [];
  return s.split(PLACEHOLDER).map((part, i) => part.toUpperCase() + (kept[i] || '')).join('');
};
const keysByText = new Map();
for (const key of Object.keys(ui)) {
  if (/^scripts\/.*\x04/.test(key)) continue; // a text of one screen only: a deliberate exception
  const text = body(key).toLowerCase();
  if (!keysByText.has(text)) keysByText.set(text, []);
  keysByText.get(text).push(key);
}
let changed = 0, added = 0, bad = 0;
for (const line of fs.readFileSync(__dirname + '/fixes.txt', 'utf8').split(/\r?\n/)) {
  if (!line) continue;
  const at = line.indexOf('=>');
  const english = line.slice(0, at), spanish = line.slice(at + 2);
  if (at < 1 || placeholders(english) !== placeholders(spanish)) { console.log('BAD', line.slice(0, 140)); bad++; continue; }
  for (const key of keysByText.get(english.toLowerCase()) || []) {
    const text = body(key);
    const value = text === text.toUpperCase() && text !== english ? upper(spanish) : spanish;
    if (ui[key] !== value) { ui[key] = value; changed++; }
  }
  if (!(english in ui)) { ui[english] = spanish; added++; }
}
console.log('changed', changed, 'added', added, 'bad', bad, 'total', Object.keys(ui).length);
if (!bad) fs.writeFileSync(FILE, JSON.stringify(catalog, null, 1) + '\n');
