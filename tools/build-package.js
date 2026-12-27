// Builds the shareable zip in dist/: translation, F2 unit panel and manual, with every credit the licences require.
const { execFileSync, spawnSync } = require('child_process');
const crypto = require('crypto'), fs = require('fs'), path = require('path');
const ROOT = path.join(__dirname, '..');
const VERSION = fs.readFileSync(path.join(ROOT, 'mod/defilade_zh/VERSION'), 'utf8').trim();
const NAME = `Defilade-Espanol-Info-${VERSION.replace(/^v/, '')}`;
const DIST = path.join(ROOT, 'dist'), OUT = path.join(DIST, NAME), ZIP = OUT + '.zip';
// Never package what the checks reject.
for (const check of ['check.js', 'check-scripts.js', 'check-features.js']) {
  if (spawnSync(process.execPath, [path.join(__dirname, check)], { stdio: 'inherit' }).status !== 0) throw new Error(check + ' failed: nothing was built');
}
if (fs.existsSync(OUT) || fs.existsSync(ZIP)) throw new Error('already built, raise mod/defilade_zh/VERSION or empty dist/: ' + NAME);
fs.mkdirSync(OUT, { recursive: true });
fs.cpSync(path.join(ROOT, 'mod'), OUT, { recursive: true });
fs.copyFileSync(path.join(ROOT, 'manual/index.html'), path.join(OUT, 'Manual de unidades.html'));

// The log of untranslated texts is a maintenance aid: off in the shared copy.
const config = path.join(OUT, 'defilade_zh/config.cfg');
const settings = fs.readFileSync(config, 'utf8');
if (!settings.includes('log_missing = true')) throw new Error('log_missing not found in config.cfg');
fs.writeFileSync(config, settings.replace('log_missing = true', 'log_missing = false'));

// So is the record of each battle.
fs.rmSync(path.join(OUT, 'defilade_zh/session_log.gd'));

// Windows line endings on every text we write: cmd.exe misreads a UTF-8 batch file without them.
const read = file => fs.readFileSync(path.join(__dirname, 'package', file), 'utf8').replaceAll('{{VERSION}}', VERSION);
const write = (file, text) => fs.writeFileSync(path.join(OUT, file), text.replace(/\r?\n/g, '\r\n'));
for (const file of ['INSTALAR.bat', 'DESINSTALAR.bat', 'LEEME.txt']) write(file, read(file));
write('CREDITOS-Y-LICENCIAS.txt', read('CREDITOS.txt') + '\n' + fs.readFileSync(path.join(ROOT, 'docs/upstream-credits.txt'), 'utf8'));

execFileSync(path.join(process.env.SystemRoot, 'System32/tar.exe'), ['-a', '-c', '-f', ZIP, '-C', OUT, ...fs.readdirSync(OUT)]);
console.log(ZIP, '\nSHA-256', crypto.createHash('sha256').update(fs.readFileSync(ZIP)).digest('hex'));
