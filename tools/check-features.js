// Runs every tests/*_test.gd with the same Godot version as the game. Exits with 1 when a test fails.
const { execFile } = require('child_process');
const fs = require('fs'), path = require('path');
const ROOT = path.join(__dirname, '..');
const GODOT = path.join(ROOT, '.tools', 'godot', 'Godot_v4.7.1-stable_win64_console.exe');
const PROJECTS = path.join(ROOT, '.tools', 'test-project');

// Each test has its own project folder, so they can run at the same time.
function prepareProject(test) {
  const PROJECT = path.join(PROJECTS, path.basename(test, '.gd'));
  fs.mkdirSync(path.join(PROJECT, 'defilade_zh'), { recursive: true });
  fs.writeFileSync(path.join(PROJECT, 'project.godot'), 'config_version=5\n\n[application]\nconfig/name="defilade-es-info tests"\n');
  for (const script of fs.readdirSync(path.join(ROOT, 'mod/defilade_zh')).filter(file => /\.gd$|_es\.json$|^logo\.png$/.test(file))) {
    fs.copyFileSync(path.join(ROOT, 'mod/defilade_zh', script), path.join(PROJECT, 'defilade_zh', script));
  }
  fs.copyFileSync(path.join(ROOT, 'tests', test), path.join(PROJECT, 'test.gd'));
  return PROJECT;
}

function runTest(test) {
  const project = prepareProject(test);
  // Its own data folder, so the tests never touch the player's.
  const env = { ...process.env, APPDATA: path.join(project, 'data') };
  const args = ['--headless', '--path', project, '--script', 'res://test.gd'];
  return new Promise(resolve => execFile(GODOT, args, { encoding: 'utf8', timeout: 60000, env }, (error, stdout, stderr) => {
    const output = `${stdout}${stderr}`;
    const summary = output.split(/\r?\n/).filter(line => /all passed|FAILED|ERROR|at:/.test(line)).join('\n');
    const ok = !error && output.includes('all passed') && !/^(SCRIPT |USER )?ERROR:/m.test(output);
    resolve({ ok, summary: ok ? summary : `FAILED ${test}\n${summary}` });
  }));
}

async function main() {
  fs.rmSync(PROJECTS, { recursive: true, force: true });
  const results = await Promise.all(fs.readdirSync(path.join(ROOT, 'tests')).filter(file => file.endsWith('_test.gd')).map(runTest));
  fs.rmSync(PROJECTS, { recursive: true, force: true });
  for (const { summary } of results) console.log(summary);
  process.exit(results.every(result => result.ok) ? 0 : 1);
}

main();
