// Builds fichas_es.json (in-game F2 panel) from the manual's cards, and hooks ficha.gd into bootstrap.gd.
const fs = require('fs');
const DIR = require('path').join(__dirname, '../mod/defilade_zh') + '/';
const html = fs.readFileSync(require('path').join(__dirname, '../manual/index.html'), 'utf8');
const block = (id, end) => { const s = html.indexOf(`$('${id}').innerHTML=[`) + `$('${id}').innerHTML=`.length; return eval(html.slice(s, html.indexOf(end, s))); };
const cards = [...block('inf', '.map(card)'), ...block('veh', '.map(card)')].map(([name, , use, how, avoid]) => ({ name, use, how, avoid: avoid || '' }));
const rows = [...block('def', '.map(row)'), ...block('air', '.map(row)')].map(([name, use]) => ({ name, use, how: '', avoid: '' }));
const byName = Object.fromEntries([...cards, ...rows].map(u => [u.name, u]));

const LABELS = {
  'Fusileros': ['RIFLE SQUAD', 'RIFLES'], 'Ametralladora': ['MG TEAM'], 'Anticarro': ['AT TEAM'], 'Reconocimiento': ['RECON TEAM'],
  'Zapadores': ['ENGINEERS'], 'Apoyo': ['SUPPORT SQUAD'], 'MANPADS': ['MANPADS'], 'Equipo MANPADS': ['MANPADS TEAM'],
  'Morteros': ['MORTAR SECTION', 'MORTARS', 'MORTAR TEAM'], 'ATGM': ['ATGM TEAM'],
  'Fuerzas especiales': ['SPECIAL FORCES'], 'Francotiradores': ['SNIPER PAIR', 'RECON SQUAD'],
  'IFV + fusileros': ['IFV + RIFLES'], 'APC + fusileros': ['APC + RIFLES'], '2 MRAP + fusileros': ['2 MAXXPRO + RIFLES', '2 KOZAK-5 + RIFLES', '2 MRAP + RIFLES'],
  '2 transportes': ['CARRIERS'], 'Artillería': ['ARTILLERY'],
  'Torre': ['THE TOWER', 'TOWER'], 'Depósito de suministros': ['SUPPLY DUMP'], 'Sacos terreros': ['SANDBAGS'], 'Túnel': ['TUNNEL'],
  'Acceso al túnel': ['TUNNEL HATCH'], 'Cuartel subterráneo': ['TUNNEL BARRACKS'], 'Puesto médico del túnel': ['TUNNEL AID POST'],
  'Carga C4': ['C4 CHARGE'], 'Foso de estacas': ['PUNJI PIT'], 'Cable trampa': ['TRIPWIRE'], 'Tronco con púas': ['SPIKE LOG'],
  'Derrumbe': ['DEADFALL'], 'Bomba trampa (IED)': ['IED'], 'Pelotón mecanizado': ['MECH SQUAD'], 'Operador de dron': ['DRONE OP', 'DRONE TEAM'],
  'Tanque': ['TANK', 'M1A2', '2A7V', 'T-90', 'T-90M', 'T-72'], 'M2A3 y BMP-3': ['M2A3', 'BMP-3'], 'M1130 y BTR-80': ['M1130', 'BTR-80'],
  'MRAP': ['MRAP'], 'Technical': ['TECHNICAL'], 'Antiaéreo': ['AIR DEFENCE', 'FLAKPANZER'], 'M119 y Grad': ['M119 HOWITZER', 'GRAD'],
  'TOS-1A': ['TOS-1A'], 'Helicóptero de ataque': ['AH-64 GUNSHIP', 'AH-64', 'KA-52', 'HIND GUNSHIP', 'HIND', 'GUNSHIP', 'HELICOPTER'], 'UH-60': ['UH-60', 'BLACK HAWK'],
  'Excavadora': ['DIGGER'], 'Carro puente': ['BRIDGE TANK'],
  'Base avanzada': ['FORWARD BASE'], 'Puesto avanzado': ['OUTPOST'], 'Camión de suministros': ['SUPPLY LORRY'], 'Camión de munición': ['AMMO TRUCK'],
  'Tienda médica': ['MEDIC TENT'], 'Cuartel': ['BARRACKS'], 'Fábrica': ['FACTORY'], 'I+D': ['RESEARCH'], 'Helipuerto': ['HELIPAD'],
  'Trinchera': ['TRENCH'], 'Alambrada': ['WIRE'], 'Minas': ['MINES'], 'Zanja y obstáculos anticarro': ['TANK TRENCH', 'TANK TRAPS'],
  'Red de camuflaje': ['CAMO NET'], 'Búnker': ['BUNKER'], 'Ametralladora fija': ['MACHINE GUN'],
  'Vehículo utilitario': ['UTILITY VEHICLE'], 'Katyusha': ['KATYUSHA'], 'Scud': ['SCUD'], '4x4': ['4X4'],
  'Dron terrestre': ['LAND DRONE'], 'Camión radar': ['RADAR TRUCK'], 'Búnker de hormigón': ['CONCRETE BUNKER'],
  'Muro de hormigón': ['CONCRETE WALL'], 'Muro protector': ['BLAST WALL'], 'Línea defensiva': ['DEFENCE LINE'],
  'Camilleros': ['MEDEVAC'], 'Muelles': ['THE DOCKS', 'DOCKS'], 'Silo de misiles': ['MISSILE SILO'],
  'Bombardeo': ['AIR STRIKE'], 'A-10 o Su-35': ['A-10 STRIKE', 'SU-35 STRIKE'], 'Bomba guiada': ['GUIDED BOMB'], 'Napalm': ['NAPALM'],
  'Lanzaminas': ['MINE DROP'], 'Dron kamikaze': ['ONE-WAY DRONE'], 'Bomba nuclear': ['TACTICAL NUKE'],
};

// Only figures the game itself states in its own texts.
const STATS = {
  'Ametralladora': [['Arma', 'Ametralladora'], ['Cinta', '100 balas'], ['Cadencia', '800 disparos/min']],
  'Anticarro': [['Arma', 'Lanzacohetes'], ['Objetivo', 'Vehículos y casas']],
  'Reconocimiento': [['Equipo', 'Tirador y operador de drones'], ['Tirador', '58 de daño a 74 m']],
  'Operador de dron': [['Arma', '4 drones FPV, uno cada vez'], ['Aciertan', 'Llegan cerca de la mitad']],
  'Puesto avanzado': [['Armas', '2 ametralladoras']],
  'MANPADS': [['Arma', 'Misil antiaéreo'], ['Helicóptero', 'Cae de 1 impacto']],
  'Equipo MANPADS': [['Arma', 'Misil antiaéreo'], ['Helicóptero', 'Cae de 1 impacto']],
  'Morteros': [['Arma', 'Mortero de 60 mm'], ['Alcance', 'De 42 a 210 m'], ['Munición', '18 granadas por mortero']],
  'Fuerzas especiales': [['Equipo', 'Ametralladora, francotirador, RPG y dron'], ['Despliegue', 'Hasta 400 m de tus bases']],
  'IFV + fusileros': [['M2A3', 'Cañón y misil TOW'], ['BMP-3', 'Cañones de 30 y 100 mm, y misil'], ['Misil TOW', '2 de frente o 1 de lado a un tanque'], ['Recarga TOW', '45 s']],
  'APC + fusileros': [['M1130', 'Ametralladora .50'], ['BTR-80', 'Ametralladora de 14,5 mm']],
  '2 MRAP + fusileros': [['Arma', 'Ametralladora pesada'], ['Munición', '4 cajas por camión'], ['Aguanta', 'Más de 1 cohete']],
  'M2A3 y BMP-3': [['M2A3', 'Cañón y misil TOW'], ['BMP-3', 'Cañones de 30 y 100 mm, y misil'], ['Pasajeros', '10 dentro'], ['Misil TOW', '2 de frente o 1 de lado'], ['Recarga TOW', '45 s']],
  'M1130 y BTR-80': [['M1130', 'Ametralladora .50'], ['BTR-80', 'Ametralladora de 14,5 mm'], ['Pasajeros', '10 dentro y 6 encima']],
  'MRAP': [['Arma', 'Ametralladora pesada'], ['Pasajeros', '7 u 8'], ['Munición', '4 cajas'], ['Aguanta', 'Más de 1 cohete']],
  'Antiaéreo': [['Azul', 'Dos cañones de 35 mm'], ['Rojo', 'Misiles guiados']],
  'M119 y Grad': [['M119', 'Obús de 105 mm, 8 disparos'], ['Grad', '30 cohetes, hasta 170 m']],
  'Katyusha': [['Arma', '7 cohetes'], ['Alcance', 'Hasta 136 m']],
  'TOS-1A': [['Arma', '24 cohetes termobáricos']],
  'Helicóptero de ataque': [['Arma', 'Cohetes; cañón según modelo'], ['Aguanta', 'Cae de 1 impacto anticarro']],
  'UH-60': [['Arma', '2 ametralladoras minigun'], ['Pasajeros', '12']],
  'Dron terrestre': [['Arma', '2 granadas de mortero'], ['Aguanta', 'Cae de 1 cohete']],
  'Carro puente': [['Puente', '40 m']],
  '4x4': [['Dentro', 'Conductor y 3 fusileros']],
};
for (const [name, stats] of Object.entries(STATS)) { if (!byName[name]) throw new Error('stats: ' + name); byName[name].stats = stats; }

const ui = JSON.parse(fs.readFileSync(DIR + 'messages_es.json', 'utf8')).ui;
const bootFile = DIR + 'bootstrap.gd';
let boot = fs.readFileSync(bootFile, 'utf8');
const table = boot.slice(boot.indexOf('const TARJETAS := {'), boot.indexOf('\n}', boot.indexOf('const TARJETAS := {')));
const cardName = label => (table.match(new RegExp('"' + label.replace(/[-+]/g, '\\$&') + '":"([^"]*)"')) || [])[1];

// A card may already carry its Spanish name, so each unit is indexed by every name it can show.
const out = {}, clashes = [];
const put = (key, unit) => { const k = key.toUpperCase(); if (out[k] && out[k] !== unit) clashes.push(`${k}: ${out[k].name} / ${unit.name}`); else out[k] = unit; };
for (const [name, labels] of Object.entries(LABELS)) {
  if (!byName[name]) throw new Error('not in the manual: ' + name);
  for (const label of labels) put(label, byName[name]);
}
for (const [name, labels] of Object.entries(LABELS)) for (const label of labels)
  for (const spanish of [cardName(label), ui[label], ui['script\x04' + label]]) if (spanish) put(spanish, byName[name]);
fs.writeFileSync(DIR + 'fichas_es.json', JSON.stringify(out, null, 1));

const anchor = '\tget_tree().node_added.connect(_nueva_tarjeta)\n';
if (!boot.includes('_cargar_ficha')) {
  if (boot.split(anchor).length !== 2) throw new Error('anchor not found');
  boot = boot.replace(anchor, anchor + '\t_cargar_ficha()\n');
  boot = boot.trimEnd() + `

# El panel de F2 va aparte: si falla, la traducción sigue funcionando.
func _cargar_ficha() -> void:
	var ruta := _base_dir.path_join("ficha.gd")
	if _lang != "es" or not FileAccess.file_exists(ruta):
		return
	var guion := load(ruta) as GDScript
	if guion == null or not guion.can_instantiate():
		push_warning("[Ficha F2] No se ha podido cargar")
		return
	var panel: Node = guion.new()
	panel.call("setup", _base_dir)
	add_child(panel)
`;
  fs.writeFileSync(bootFile, boot);
}
const unused = Object.keys(byName).filter(n => !LABELS[n]);
console.log('keys', Object.keys(out).length, 'clashes', clashes, 'unused', unused);
