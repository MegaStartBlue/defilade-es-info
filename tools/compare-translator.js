// Compares the working translator.gd with an earlier one over the whole catalogue: node tools/compare-translator.js [git-ref, default HEAD]
// Every catalogue text is tried as written, in lower case and capitalised. Exits with 1 when a text as written changes.
const { execFileSync, spawn } = require('child_process');
const fs = require('fs'), path = require('path');
const ROOT = path.join(__dirname, '..');
const MOD = path.join(ROOT, 'mod/defilade_zh');
const GODOT = path.join(ROOT, '.tools/godot/Godot_v4.7.1-stable_win64_console.exe');
const PROJECT = path.join(ROOT, '.tools/compare-project');
const ref = process.argv[2] || 'HEAD';
// The catalogue is split between this many Godot processes.
const PARTS = 4;

const RUNNER = `extends SceneTree
func _init() -> void:
	var part := int(OS.get_cmdline_user_args()[0])
	var before = load("res://before/translator.gd").new()
	var after = load("res://after/translator.gd").new()
	for translator in [before, after]:
		translator.load_bundle("res://messages_es.json", "res://patterns_es.json")
	var ui: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://messages_es.json"))["ui"]
	var rows := []
	var checked := 0
	var position := 0
	for key: String in ui:
		position += 1
		if position % ${PARTS} != part:
			continue
		var cut := key.find("\\u0004")
		var ctx := key.left(cut) if cut >= 0 else ""
		var source := key.substr(cut + 1)
		for variant: String in [source, source.to_lower(), source.capitalize()]:
			checked += 1
			var old: String = before._resolve(variant, ctx)
			var new: String = after._resolve(variant, ctx)
			if old != new:
				rows.append({"exact": variant == source, "ctx": ctx, "text": variant, "before": old, "after": new})
	var out := FileAccess.open("res://result%d.json" % part, FileAccess.WRITE)
	out.store_string(JSON.stringify({"checked": checked, "rows": rows}))
	out.close()
	quit()
`;

fs.rmSync(PROJECT, { recursive: true, force: true });
for (const dir of ['before', 'after']) fs.mkdirSync(path.join(PROJECT, dir), { recursive: true });
fs.writeFileSync(path.join(PROJECT, 'project.godot'), 'config_version=5\n\n[application]\nconfig/name="compare translator"\n');
fs.writeFileSync(path.join(PROJECT, 'run.gd'), RUNNER);
fs.writeFileSync(path.join(PROJECT, 'before/translator.gd'), execFileSync('git', ['show', `${ref}:mod/defilade_zh/translator.gd`], { cwd: ROOT }));
for (const dir of ['before', 'after']) fs.copyFileSync(path.join(MOD, 'typed_text.gd'), path.join(PROJECT, dir, 'typed_text.gd'));
fs.copyFileSync(path.join(MOD, 'translator.gd'), path.join(PROJECT, 'after/translator.gd'));
for (const file of ['messages_es.json', 'patterns_es.json']) fs.copyFileSync(path.join(MOD, file), path.join(PROJECT, file));

function runPart(part) {
  return new Promise((resolve, reject) => {
    const godot = spawn(GODOT, ['--headless', '--path', PROJECT, '--script', 'res://run.gd', '--', String(part)], { timeout: 300000 });
    let log = '';
    for (const stream of [godot.stdout, godot.stderr]) stream.on('data', chunk => { log += chunk; });
    godot.on('error', reject);
    godot.on('close', () => {
      const result = path.join(PROJECT, `result${part}.json`);
      if (!fs.existsSync(result)) return reject(new Error(`part ${part} of the comparison did not finish:\n${log}`));
      // Godot writes \u0004 as it is, which JSON.parse refuses.
      resolve(JSON.parse(fs.readFileSync(result, 'utf8').replace(/[\x00-\x1f]/g, '|')));
    });
  });
}

Promise.all([...Array(PARTS).keys()].map(runPart)).then(results => {
  fs.rmSync(PROJECT, { recursive: true, force: true });
  const checked = results.reduce((sum, result) => sum + result.checked, 0);
  const rows = results.flatMap(result => result.rows);
  const exact = rows.filter(row => row.exact);
  console.log(`checked ${checked}, texts as written that changed ${exact.length}, case variants that changed ${rows.length - exact.length}`);
  for (const row of [...exact, ...rows.filter(row => !row.exact)].slice(0, 40)) console.log(JSON.stringify(row));
  process.exit(exact.length ? 1 : 0);
});
