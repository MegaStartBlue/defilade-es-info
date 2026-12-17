// Short unit names: production cards only fit about 10 letters. Updates the catalog and the card table of the improved version.
const fs = require('fs');
const DIR = require('path').join(__dirname, '../mod/defilade_zh') + '/';
const SHORT = {
  'RIFLE SQUAD': 'FUSILEROS', 'MG TEAM': 'AMETRALL.', 'AT TEAM': 'ANTICARRO', 'RECON TEAM': 'RECON.',
  'RECON SQUAD': 'SNIPERS', 'SUPPORT SQUAD': 'APOYO', 'MANPADS TEAM': 'EQ. MANPADS', 'ATGM TEAM': 'ATGM',
  'SPECIAL FORCES': 'F. ESPEC.', 'SNIPER PAIR': 'SNIPERS', 'MORTAR SECTION': 'MORTEROS', 'MORTAR TEAM': 'MORTERO',
  'MECH SQUAD': 'MECANIZ.', 'MOTOR SQUAD': 'MOTORIZ.', 'DRONE TEAM': 'DRONES', 'DRONE OP': 'OP. DRON',
  'AIR DEFENCE': 'ANTIAÉREO', 'AMMO TRUCK': 'MUNICIÓN', 'BRIDGE TANK': 'PUENTES', 'UTILITY VEHICLE': 'UTILITARIO',
  'TECHNICAL': 'TECHNICAL', 'HIND GUNSHIP': 'HIND', 'LAND DRONE': 'DRON TERR.', 'ONE-WAY DRONE': 'KAMIKAZE',
  'MEDEVAC': 'CAMILLEROS', 'AIR STRIKE': 'BOMBAS', 'GUIDED BOMB': 'B. GUIADA', 'MINE DROP': 'MINAS B52',
  'TACTICAL NUKE': 'NUCLEAR', 'CARRIERS': '2 APC', 'Carriers': '2 APC',
  'IFV + RIFLES': 'IFV + FUS.', 'IFV + rifles': 'IFV + fus.', 'APC + RIFLES': 'APC + FUS.', 'APC + rifles': 'APC + fus.',
  '2 MAXXPRO + RIFLES': '2 MRAP+FUS', '2 MaxxPro + rifles': '2 MRAP+fus', '2 KOZAK-5 + RIFLES': '2 MRAP+FUS', '2 Kozak-5 + rifles': '2 MRAP+fus',
};
const catalogFile = DIR + 'messages_es.json';
const catalog = JSON.parse(fs.readFileSync(catalogFile, 'utf8'));
for (const [english, spanish] of Object.entries(SHORT)) {
  catalog.ui[english] = spanish;
  catalog.ui['script\x04' + english] = spanish;
}
catalog.ui['script\x04INFANTRY tab, RIFLE SQUAD'] = 'Pestaña INFANTERÍA, FUSILEROS';
catalog.ui['script\x04INFANTRY TAB, RIFLE SQUAD'] = 'PESTAÑA INFANTERÍA, FUSILEROS';
fs.writeFileSync(catalogFile, JSON.stringify(catalog, null, 1) + '\n');

const scriptFile = DIR + 'bootstrap.gd';
let script = fs.readFileSync(scriptFile, 'utf8');
const start = script.indexOf('const TARJETAS := {'), end = script.indexOf('\n}', start);
let table = script.slice(start, end), synced = 0;
for (const [english, spanish] of Object.entries(SHORT)) {
  const entry = new RegExp('"' + english + '":"[^"]*"');
  if (entry.test(table)) { table = table.replace(entry, `"${english}":"${spanish}"`); synced++; }
}
script = script.slice(0, start) + table + script.slice(end);
fs.writeFileSync(scriptFile, script);
const longest = Math.max(...Object.values(SHORT).map(s => s.length));
console.log('names', Object.keys(SHORT).length, 'card table synced', synced, 'longest', longest);
