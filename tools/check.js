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
// The order line of a vehicle card shares its row with the DATOS and VIGILAR buttons.
const ORDER_LINE_MAX = 15;
const ORDERS = [
  'IN LINE AT THE BASE', 'WAITING FOR SUPPLY', 'WAITING FOR CRATES', 'TO A TRUCK TO RE-ARM', 'TO A BASE TO RE-ARM',
  'ENGINEER AT WORK', 'NEEDS AN ENGINEER', 'TRACK COMING OFF', 'GUN SILENT', 'A MAN IS COMING', 'NEEDS A SOLDIER', 'CANNOT LAY',
  'WAITING TO CROSS', "AT THE MEN'S PACE", 'WAITING FOR ITS MEN', 'OUT OF AMMUNITION', 'GUIDING MISSILE', 'HOLDING FIRE', 'IMMOBILISED',
];
for (const order of ORDERS) {
  const spanish = ui['script\x04' + order] ?? ui[order];
  if (!spanish) errors.push('order without translation: ' + order);
  else if (spanish.length > ORDER_LINE_MAX) errors.push(`order too long for the vehicle card: ${order} => ${spanish}`);
}
// PRICE is also a soldier's surname: only the page that shows costs may translate it.
for (const key of ['PRICE', 'Price', 'script\x04PRICE']) if (key in ui) errors.push('a surname would be translated: ' + JSON.stringify(key));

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
