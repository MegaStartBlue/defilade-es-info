// Gives every rule of patterns_es.json its index word, so a text only tries the rules that share a word with it: node tools/index-patterns.js
// Rules without a word that must appear stay without one and are tried on every text. Exits with 1 when too many are left.
const fs = require('fs'), path = require('path');
const FILE = path.join(__dirname, '..', 'mod/defilade_zh/patterns_es.json');
const MAX_UNINDEXED = 120;

const raw = fs.readFileSync(FILE, 'utf8');
const rules = JSON.parse(raw);

// The parts of a regex that are always present, with \0 where anything variable stands.
function literals(regex) {
  let out = '', depth = 0;
  for (let i = 0; i < regex.length; i++) {
    let token = regex[i], variable = false;
    if (token === '\\') {
      token = regex[++i];
      variable = /[A-Za-z\d]/.test(token);
    } else if (token === '[') {
      while (regex[++i] !== ']') if (regex[i] === '\\') i++;
      variable = true;
    } else if (token === '(') { depth++; variable = true; }
    else if (token === ')') { depth--; variable = true; }
    else if (token === '|' && depth === 0) return '';
    else if ('.*+?{}'.includes(token)) variable = true;
    else if (token === '^' || token === '$') { if (depth === 0) out += ' '; continue; }
    if (/[?*{]/.test(regex[i + 1] || '')) variable = true;
    if (depth > 0 || variable) out += '\0'; else out += token;
  }
  return out;
}

function words(rule) {
  const text = literals(rule.regex);
  return [...text.matchAll(/[A-Za-z][A-Za-z']*/g)]
    .filter(m => text[m.index - 1] !== '\0' && text[m.index - 1] !== "'" && text[m.index + m[0].length] !== '\0')
    .map(m => m[0]);
}

const uses = new Map();
for (const rule of rules) for (const word of new Set(words(rule))) uses.set(word, (uses.get(word) || 0) + 1);

let indexed = 0;
for (const rule of rules) {
  if (rule.key) continue;
  const candidates = words(rule).sort((a, b) => uses.get(a) - uses.get(b) || b.length - a.length);
  if (candidates.length) { rule.key = candidates[0]; indexed++; }
}
fs.writeFileSync(FILE, JSON.stringify(rules, null, 1) + (raw.endsWith('\n') ? '\n' : ''));
const left = rules.filter(rule => !rule.key);
console.log(`rules ${rules.length}, indexed now ${indexed}, tried on every text ${left.length}`);
process.exit(left.length > MAX_UNINDEXED ? 1 : 0);
