// Runs tests/match_history_test.gd with the same Godot version as the game. Exits with 1 when a test fails.
const { spawnSync } = require('child_process');
const fs = require('fs'), path = require('path');
const ROOT = path.join(__dirname, '..');
const GODOT = path.join(ROOT, '.tools', 'godot', 'Godot_v4.7.1-stable_win64_console.exe');
const PROJECT = path.join(ROOT, '.tools', 'test-project');

fs.rmSync(PROJECT, { recursive: true, force: true });
fs.mkdirSync(path.join(PROJECT, 'defilade_zh'), { recursive: true });
fs.writeFileSync(path.join(PROJECT, 'project.godot'), 'config_version=5\n\n[application]\nconfig/name="defilade-es-info tests"\n');
fs.copyFileSync(path.join(ROOT, 'mod/defilade_zh/match_history.gd'), path.join(PROJECT, 'defilade_zh/match_history.gd'));
fs.copyFileSync(path.join(ROOT, 'tests/match_history_test.gd'), path.join(PROJECT, 'test.gd'));
// Its own data folder, so the tests never touch the player's.
const env = { ...process.env, APPDATA: path.join(PROJECT, 'data') };
const run = spawnSync(GODOT, ['--headless', '--path', PROJECT, '--script', 'res://test.gd'], { encoding: 'utf8', timeout: 60000, env });
const output = `${run.stdout}${run.stderr}`;
const passed = run.status === 0 && output.includes('all passed') && !/SCRIPT ERROR/.test(output);
console.log(output.split(/\r?\n/).filter(line => /match history|FAILED|ERROR|at:/.test(line)).join('\n'));
fs.rmSync(PROJECT, { recursive: true, force: true });
process.exit(passed ? 0 : 1);
