// Parses every GDScript file of the mod with the same Godot version as the game, so syntax and type errors show here instead of in the game.
// Needs Godot 4.7.1 in .tools/godot (see docs/testing.md). Exits with 1 when any script has an error.
const fs = require('fs');
const path = require('path');
const { execFile } = require('child_process');

const ROOT = path.join(__dirname, '..');
const MOD = path.join(ROOT, 'mod', 'defilade_zh');
const GODOT = path.join(ROOT, '.tools', 'godot', 'Godot_v4.7.1-stable_win64_console.exe');
const PROJECT = path.join(ROOT, '.tools', 'check-project');

function prepareProject() {
  fs.rmSync(PROJECT, { recursive: true, force: true });
  fs.mkdirSync(path.join(PROJECT, 'defilade_zh'), { recursive: true });
  fs.writeFileSync(path.join(PROJECT, 'project.godot'), 'config_version=5\n\n[application]\nconfig/name="defilade-es-info check"\n');
  for (const file of fs.readdirSync(MOD).filter(f => f.endsWith('.gd'))) {
    fs.copyFileSync(path.join(MOD, file), path.join(PROJECT, 'defilade_zh', file));
  }
}

function checkScript(file) {
  const args = ['--headless', '--path', PROJECT, '--check-only', '--script', `res://defilade_zh/${file}`];
  return new Promise(resolve => execFile(GODOT, args, { encoding: 'utf8', timeout: 120000 }, (error, stdout, stderr) => {
    const output = `${stdout}${stderr}`;
    const problems = output.split(/\r?\n/).filter(line => /SCRIPT ERROR|Parse Error|Parser Error|Compile Error|Failed to load script/i.test(line));
    resolve({ file, ok: !error && problems.length === 0, problems, status: error ? error.code ?? error.signal : 0, output });
  }));
}

if (!fs.existsSync(GODOT)) {
  console.error(`Godot not found at ${GODOT}. See docs/testing.md.`);
  process.exit(1);
}
async function main() {
  prepareProject();
  const results = await Promise.all(fs.readdirSync(MOD).filter(f => f.endsWith('.gd')).map(checkScript));
  fs.rmSync(PROJECT, { recursive: true, force: true });
  for (const { file, ok, problems, status, output } of results) {
    console.log(ok ? `ok     ${file}` : `ERROR  ${file} (exit ${status})`);
    if (!ok) for (const line of (problems.length ? problems : output.split(/\r?\n/).slice(-15))) console.log(`       ${line}`);
  }
  const failed = results.filter(result => !result.ok).length;
  console.log(failed ? `${failed} script(s) with errors` : 'all scripts parse');
  process.exit(failed ? 1 : 0);
}

main();
