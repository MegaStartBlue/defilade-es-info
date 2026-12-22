// Declares support for a game version: node tools/set-game-version.js 0.1.262 27570000
// Updates tools/supported.json and the version written in the public documents.
const fs = require('fs'), path = require('path');
const [version, build] = process.argv.slice(2);
if (!/^\d+\.\d+\.\d+$/.test(version || '') || !/^\d+$/.test(build || '')) throw new Error('usage: set-game-version.js X.Y.Z BUILD');
const FILE = path.join(__dirname, 'supported.json');
const DOCUMENTS = ['README.md', 'tools/package/LEEME.txt', 'manual/index.html'].map(file => path.join(__dirname, '..', file));
const supported = JSON.parse(fs.readFileSync(FILE, 'utf8'));
const before = `versión ${supported.game}`, after = `versión ${version}`;

const texts = DOCUMENTS.map(file => fs.readFileSync(file, 'utf8'));
const missing = DOCUMENTS.filter((_, i) => !texts[i].includes(before));
if (missing.length) throw new Error(`"${before}" not found, nothing was changed: ${missing.join(', ')}`);
DOCUMENTS.forEach((file, i) => fs.writeFileSync(file, texts[i].replaceAll(before, after)));
fs.writeFileSync(FILE, JSON.stringify({ ...supported, game: version, build }, null, 2) + '\n');
console.log('now supported:', version, 'build', build);
