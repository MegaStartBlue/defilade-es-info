// Checks the mod's data before a release. Exits with an error if the game could show something broken.
const fs = require('fs'), path = require('path');
const MOD = path.join(__dirname, '../mod/defilade_zh');
const json = file => JSON.parse(fs.readFileSync(path.join(MOD, file), 'utf8'));
const errors = [];
const PLACEHOLDER = /%%|%[-+0-9.]*[sdf]/gi;
const placeholders = text => (text.match(PLACEHOLDER) || []).join(' ').toLowerCase();

const { ui } = json('messages_es.json');
let mismatched = 0;
for (const [key, spanish] of Object.entries(ui)) {
  const english = key.replace(/^.*\x04/, '');
  if (placeholders(english) !== placeholders(String(spanish))) { mismatched++; if (process.argv.includes('--list')) console.log(JSON.stringify(english.slice(0, 90)), '=>', String(spanish).slice(0, 90)); }
}
for (const { regex } of json('patterns_es.json')) {
  try { new RegExp(regex); } catch { if (!/\(\?[<i]/.test(regex)) errors.push('pattern does not compile: ' + regex); }
}
for (const [label, unit] of Object.entries(json('fichas_es.json'))) {
  if (label !== label.toUpperCase()) errors.push('unit label must be upper case: ' + label);
  if (!unit.name || !unit.use) errors.push('unit without name or description: ' + label);
}
if (!/^v\d+\.\d+\.\d+$/.test(fs.readFileSync(path.join(MOD, 'VERSION'), 'utf8').trim())) errors.push('VERSION is not vX.Y.Z');
console.log('texts', Object.keys(ui).length, 'placeholder mismatches', mismatched, 'errors', errors.length);
errors.forEach(error => console.error(error));
process.exit(errors.length ? 1 : 0);
