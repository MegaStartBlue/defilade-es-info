// Copies mod/ into the game folder, keeping a backup of what was there. The game must be closed.
const { execFileSync } = require('child_process');
const fs = require('fs'), path = require('path');
const ROOT = path.join(__dirname, '..');
const GAME = process.env.DEFILADE_DIR || 'C:/Program Files (x86)/Steam/steamapps/common/Defilade';
if (!fs.existsSync(path.join(GAME, 'Defilade.exe'))) throw new Error('Defilade.exe not found, set DEFILADE_DIR: ' + GAME);
const running = execFileSync('tasklist', ['/FI', 'IMAGENAME eq Defilade.exe', '/NH'], { encoding: 'utf8' });
if (/defilade\.exe/i.test(running)) throw new Error('close Defilade first');
const backup = path.join(ROOT, 'backups', new Date().toISOString().replace(/[:.]/g, '-'));
fs.mkdirSync(backup, { recursive: true });
for (const item of ['hid.dll', 'defilade_zh']) {
  const installed = path.join(GAME, item);
  if (fs.existsSync(installed)) fs.cpSync(installed, path.join(backup, item), { recursive: true });
  fs.cpSync(path.join(ROOT, 'mod', item), installed, { recursive: true });
}
console.log('installed in', GAME, '\nbackup', backup);
