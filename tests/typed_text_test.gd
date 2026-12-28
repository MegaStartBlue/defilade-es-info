extends SceneTree
## What a person types, and their name, is shown as written; the game's own texts are still translated.

const Translator := preload("res://defilade_zh/translator.gd")
const Typed := preload("res://defilade_zh/typed_text.gd")
const DRAWER := "scripts/ui/dossier.gdc"

var _failed := 0


## The same shape as the game's lobby chat: [name, text] lines, drawn by the node itself.
class ChatLines extends Control:
	var lines: Array = []
	var empty_line := "Nothing said yet."
	var drawn: Array = []

	func _draw() -> void:
		drawn = lines.duplicate(true)


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var translator := _translator()
	_equal("the game's own word is translated", translator._get_message(&"YES", DRAWER), &"SÍ")
	_equal("in any case", translator._get_message(&"yes", DRAWER), &"sí")
	for text in ["yes", "YES", "Yes", "ready", "3 LEFT", "yes. ready.", "yes ready"]:
		var typed := Typed.as_written(text)
		_equal("typed '%s' is left alone" % text, translator._get_message(typed, DRAWER), &"")
		_equal("and reads the same", typed.replace(Typed.MARK, ""), text)
		for word in typed.split(" "):
			_equal("also when its line is cut", translator._get_message(word, DRAWER), &"")
	_equal("wrapping keeps the words", String(translator._get_message(Typed.as_written("yes ready"), DRAWER + "#w")).replace(Typed.MARK, "").replace("\u200b", ""), "yes ready")
	translator.log_missing = true
	translator._get_message(Typed.as_written("my secret"), DRAWER)
	_equal("nothing typed is logged", translator._misses, {})

	var chat := ChatLines.new()
	var said := [["Some Player", "yes"], ["a player", "ready"]]
	chat.lines = said
	Typed.watch(chat)
	Typed.watch(chat)
	_equal("a chat that comes back is watched once", chat.draw.get_connections().size(), 1)
	root.add_child(chat)
	for i in 3:
		await process_frame
	_equal("the chat is drawn as written", chat.drawn, [[Typed.as_written("Some Player"), Typed.as_written("yes")], ["a player", Typed.as_written("ready")]])
	_equal("the game's lines are not changed", said, [["Some Player", "yes"], ["a player", "ready"]])
	_equal("and the chat gets them back", is_same(chat.lines, said), true)
	var other := Control.new()
	Typed.watch(other)
	_equal("other nodes are ignored", other.draw.get_connections().size(), 0)
	other.free()
	chat.free()
	print("typed text: %s" % ("all passed" if _failed == 0 else "%d FAILED" % _failed))
	quit(mini(_failed, 1))


func _translator() -> Translation:
	var texts := FileAccess.open("user://m.json", FileAccess.WRITE)
	texts.store_string(JSON.stringify({"ui": {"YES": "SÍ", "READY": "LISTO", "yes.": "sí.", "ready.": "listo."}}))
	texts.close()
	var rules := FileAccess.open("user://p.json", FileAccess.WRITE)
	rules.store_string(JSON.stringify([{"regex": "^(\\d+) LEFT$", "replace": "QUEDAN $1"}]))
	rules.close()
	var translator := Translator.new()
	translator.load_bundle("user://m.json", "user://p.json")
	return translator


func _equal(what: String, got: Variant, expected: Variant) -> void:
	if got != expected:
		_failed += 1
		print("FAILED %s: got %s, expected %s" % [what, got, expected])
