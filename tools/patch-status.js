// Read-only report for a game update: what changed since tools/supported.json and what the last game session logged.
const { execFileSync } = require('child_process');
const fs = require('fs'), path = require('path');
const ROOT = path.join(__dirname, '..');
const GAME = process.env.DEFILADE_DIR || 'C:/Program Files (x86)/Steam/steamapps/common/Defilade';
const APP_ID = '5246700';
const USER = path.join(process.env.APPDATA, 'Godot/app_userdata/Defilade');
const LOG = path.join(USER, 'logs/godot.log'), MISSES = path.join(USER, 'defilade_zh/misses_es.tsv');
const LOADER_RELEASES = 'https://api.github.com/repos/Minidoracat/Defilade_zh/releases/latest';
const NEWS = `https://api.steampowered.com/ISteamNews/GetNewsForApp/v2/?appid=${APP_ID}&count=5&maxlength=0`;
const supported = JSON.parse(fs.readFileSync(path.join(__dirname, 'supported.json'), 'utf8'));

const git = (...args) => execFileSync('git', args, { cwd: ROOT, encoding: 'utf8' }).trim();
const section = title => console.log('\n== ' + title);
const compare = (name, now, known) => console.log(`${now === known ? 'same   ' : 'CHANGED'} ${name}: ${known} -> ${now}`);

async function fetchJson(url) {
  const reply = await fetch(url, { headers: { 'User-Agent': 'Defilade-es-info' }, signal: AbortSignal.timeout(15000) });
  if (!reply.ok) throw new Error(`HTTP ${reply.status}`);
  return reply.json();
}

function readManifest() {
  const text = fs.readFileSync(path.join(GAME, `../../appmanifest_${APP_ID}.acf`), 'utf8');
  const field = name => (text.match(new RegExp(`"${name}"\\s+"([^"]*)"`)) || [])[1];
  return { build: field('buildid'), updated: Number(field('LastUpdated')) * 1000, settled: field('StateFlags') === '4' };
}

function reportGame() {
  section('GAME');
  const manifest = readManifest();
  compare('build', manifest.build, supported.build);
  if (!manifest.settled) console.log('PENDING Steam has not finished updating the game');
  if (!fs.existsSync(LOG)) return console.log('NO LOG  start the game once');
  const log = fs.readFileSync(LOG, 'utf8');
  if (fs.statSync(LOG).mtimeMs < manifest.updated) console.log('OLD LOG the game has not run since this update: start it, then run this again');
  compare('version', (log.match(/\[version\] v(\S+)/) || [])[1] || 'not logged', supported.game);

  section('LAST SESSION');
  const selfCheck = log.match(/\[Defilade_zh\]\D*(\d+) 檔，失敗 (\d+)/);
  console.log(selfCheck ? `loader: ${selfCheck[1]} files, ${selfCheck[2]} failed` : 'BROKEN  loader self-check missing');
  console.log((log.match(/\[Defilade_es\].*?\d+/) || ['BROKEN  Spanish catalogue not active'])[0]);
  console.log((log.match(/\[Ficha F2\] Lista.*/) || ['BROKEN  F2 panel not ready'])[0]);
  const errors = log.split(/\r?\n/).filter(line => line.includes('SCRIPT ERROR'));
  console.log('script errors:', errors.length);
  [...new Set(errors)].slice(0, 10).forEach(line => console.log('  ' + line));
  const unknown = [...new Set(log.match(/\[Ficha F2\] Sin datos: .*/g) || [])];
  unknown.forEach(line => console.log('  ' + line));
}

async function reportOnline() {
  section('LOADER (Minidoracat/Defilade_zh)');
  try { compare('release', (await fetchJson(LOADER_RELEASES)).tag_name, supported.loader); } catch (error) { console.log('UNKNOWN', error.message); }
  section('STEAM NEWS');
  try {
    for (const item of (await fetchJson(NEWS)).appnews.newsitems) console.log(new Date(item.date * 1000).toISOString().slice(0, 10), item.title, item.url);
  } catch (error) { console.log('UNKNOWN', error.message); }
}

function reportTexts() {
  section('UNTRANSLATED TEXTS SEEN IN GAME');
  if (!fs.existsSync(MISSES)) return console.log('no log of missing texts');
  console.log(execFileSync(process.execPath, [path.join(__dirname, 'list-untranslated.js'), MISSES], { encoding: 'utf8' }).trim());
}

// What the maintainer's copy noted in the last battles, next to the matches the game logged: those say which were online.
function reportBattles() {
  section('LAST BATTLES');
  const record = path.join(USER, 'defilade_zh/registro.txt'), matches = path.join(USER, 'defilade_zh/partidas.json');
  console.log(fs.existsSync(record) ? fs.readFileSync(record, 'utf8').trim().split(/\r?\n/).slice(-40).join('\n') : 'no record yet: it starts with the next battle');
  if (!fs.existsSync(matches)) return;
  for (const match of JSON.parse(fs.readFileSync(matches, 'utf8')).matches.slice(-3)) console.log('match', match.date, match.online ? 'ONLINE' : 'against the AI', match.mode, match.result);
}

function reportRepository() {
  section('REPOSITORY');
  const tag = git('describe', '--tags', '--abbrev=0');
  console.log('last release', tag, '| VERSION', fs.readFileSync(path.join(ROOT, 'mod/defilade_zh/VERSION'), 'utf8').trim());
  console.log(git('log', '--oneline', `${tag}..HEAD`) || 'nothing unreleased');
  console.log(git('status', '--short') || 'working tree clean');
}

(async () => { reportGame(); await reportOnline(); reportTexts(); reportBattles(); reportRepository(); })();
