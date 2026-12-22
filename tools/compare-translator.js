// Compares the working translator.gd with an earlier one over the whole catalogue: node tools/compare-translator.js [git-ref, default HEAD]
// Every catalogue text is tried as written, in lower case and capitalised. Exits with 1 when a text as written changes.
const { execFileSync, spawnSync } = require('child_process');
const fs = require('fs'), path = require('path');
const ROOT = path.join(__dirname, '..');
const MOD = path.join(ROOT, 'mod/defilade_zh');
const GODOT = path.join(ROOT, '.tools/godot/Godot_v4.7.1-stable_win64_console.exe');
const PROJECT = path.join(ROOT, '.tools/compare-project');
const ref = process.argv[2] || 'HEAD';

const RUNNER = `extends SceneTree
func _init() -> void:
	var before = load("res://before/translator.gd").new()
	var after = load("res://after/translator.gd").new()
	for translator in [before, after]:
		translator.load_bundle("res://messages_es.json", "res://patterns_es.json")
	var ui: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://messages_es.json"))["ui"]
	var rows := []
	var checked := 0
	for key: String in ui:
		var cut := key.find("\\u0004")
		var ctx := key.left(cut) if cut >= 0 else ""
		var source := key.substr(cut + 1)
		for variant: String in [source, source.to_lower(), source.capitalize()]:
			checked += 1
			var old: String = before._resolve(variant, ctx)
			var new: String = after._resolve(variant, ctx)
			if old != new:
				rows.append({"exact": variant == source, "ctx": ctx, "text": variant, "before": old, "after": new})
	var out := FileAccess.open("res://result.json", FileAccess.WRITE)
	out.store_string(JSON.stringify({"checked": checked, "rows": rows}))
	out.close()
	quit()
`;

fs.rmSync(PROJECT, { recursive: true, force: true });
for (const dir of ['before', 'after']) fs.mkdirSync(path.join(PROJECT, dir), { recursive: true });
fs.writeFileSync(path.join(PROJECT, 'project.godot'), 'config_version=5\n\n[application]\nconfig/name="compare translator"\n');
fs.writeFileSync(path.join(PROJECT, 'run.gd'), RUNNER);
fs.writeFileSync(path.join(PROJECT, 'before/translator.gd'), execFileSync('git', ['show', `${ref}:mod/defilade_zh/translator.gd`], { cwd: ROOT }));
fs.copyFileSync(path.join(MOD, 'translator.gd'), path.join(PROJECT, 'after/translator.gd'));
for (const file of ['messages_es.json', 'patterns_es.json']) fs.copyFileSync(path.join(MOD, file), path.join(PROJECT, file));

const run = spawnSync(GODOT, ['--headless', '--path', PROJECT, '--script', 'res://run.gd'], { encoding: 'utf8', timeout: 300000 });
const RESULT = path.join(PROJECT, 'result.json');
if (!fs.existsSync(RESULT)) throw new Error('the comparison did not finish:\n' + run.stdout + run.stderr);
const { checked, rows } = JSON.parse(fs.readFileSync(RESULT, 'utf8'));
fs.rmSync(PROJECT, { recursive: true, force: true });
const exact = rows.filter(row => row.exact);
console.log(`checked ${checked}, texts as written that changed ${exact.length}, case variants that changed ${rows.length - exact.length}`);
for (const row of [...exact, ...rows.filter(row => !row.exact)].slice(0, 40)) console.log(JSON.stringify(row));
process.exit(exact.length ? 1 : 0);
