extends SceneTree
## The after-action report names officers by rank, and a rank of two words is translated as one.

const Translator := preload("res://defilade_zh/translator.gd")
const REPORT := &"scripts/ui/after_action.gdc"
const RANKS := {
	"Second Lieutenant": "alférez",
	"First Lieutenant": "teniente",
	"Lieutenant Colonel": "teniente coronel",
	"Major": "comandante",
	"SECOND LIEUTENANT": "ALFÉREZ",
	"FIRST LIEUTENANT": "TENIENTE",
	"LIEUTENANT COLONEL": "TENIENTE CORONEL",
	"MAJOR": "COMANDANTE",
	"2LT": "Alf.",
	"1LT": "Tte.",
	"LTC": "Tcol.",
	"SR LT": "Tte. 1.º",
}

var _failed := 0


func _init() -> void:
	var translator := Translator.new()
	for rank in RANKS:
		var line := "%s MILLER" % rank
		var got := String(translator._get_message(StringName(line), REPORT))
		if got != "%s MILLER" % RANKS[rank]:
			_failed += 1
			print("FAILED %s: got %s" % [line, got])
	print("report ranks: %s" % ("all passed" if _failed == 0 else "%d FAILED" % _failed))
	quit(mini(_failed, 1))
