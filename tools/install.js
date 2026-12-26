// Installs mod/ into the game folder for testing, keeping a backup of what was there.
// It first runs the data and script checks and refuses to install if either fails.
// --wait waits until Defilade is closed instead of failing while it runs.
const { execFileSync, spawnSync } = require('child_process');
const fs = require('fs'), path = require('path');
const ROOT = path.join(__dirname, '..');
const GAME = process.env.DEFILADE_DIR || 'C:/Program Files (x86)/Steam/steamapps/common/Defilade';
const ITEMS = ['hid.dll', 'defilade_zh'];
const WAIT_STEP_MS = 2000;
const SETTLE_MS = 3000;

const sleep = ms => Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, ms);
const gameRunning = () => /defilade\.exe/i.test(execFileSync('tasklist', ['/FI', 'IMAGENAME eq Defilade.exe', '/NH'], { encoding: 'utf8' }));

function runCheck(script) {
  const run = spawnSync(process.execPath, [path.join(__dirname, script)], { stdio: 'inherit' });
  if (run.status !== 0) throw new Error(`${script} failed: nothing was installed`);
}

function filesUnder(dir) {
  if (fs.statSync(dir).isFile()) return [dir];
  return fs.readdirSync(dir).flatMap(name => filesUnder(path.join(dir, name)));
}

function sameFiles(from, to) {
  return filesUnder(from).every(file => {
    const copy = path.join(to, path.relative(from, file));
    return fs.existsSync(copy) && fs.readFileSync(copy).equals(fs.readFileSync(file));
  });
}

if (!fs.existsSync(path.join(GAME, 'Defilade.exe'))) throw new Error('Defilade.exe not found, set DEFILADE_DIR: ' + GAME);
runCheck('check.js');
runCheck('check-scripts.js');
runCheck('check-match-history.js');

if (gameRunning()) {
  if (!process.argv.includes('--wait')) throw new Error('close Defilade first, or run with --wait');
  console.log('waiting for Defilade to close...');
  while (gameRunning()) sleep(WAIT_STEP_MS);
  sleep(SETTLE_MS);
  if (gameRunning()) throw new Error('Defilade was opened again before the install: nothing was installed');
}

const backup = path.join(ROOT, 'backups', new Date().toISOString().replace(/[:.]/g, '-'));
fs.mkdirSync(backup, { recursive: true });
for (const item of ITEMS) {
  const installed = path.join(GAME, item);
  if (fs.existsSync(installed)) fs.cpSync(installed, path.join(backup, item), { recursive: true });
  fs.cpSync(path.join(ROOT, 'mod', item), installed, { recursive: true });
}
const verified = ITEMS.every(item => sameFiles(path.join(ROOT, 'mod', item), path.join(GAME, item)));
if (!verified) throw new Error('the installed files differ from mod/: restore from ' + backup);
console.log('installed and verified in', GAME, '\nbackup', backup);
