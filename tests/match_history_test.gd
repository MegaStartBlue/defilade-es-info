extends SceneTree
## Pruebas del historial de partidas. Se ejecutan con: node tools/check-match-history.js

const History := preload("res://defilade_zh/match_history.gd")
const START := "0:10:00.000  MATCH    start  RTS  |  TOWNS AND TRENCHES, WINTER  |  size MEDIUM  |  %s  |  seed 1  |  %s  |  graphics HIGH  |  rules CONQUEST 150  |  ai ECHELON"
const FRONT := "0:40:00.000  MENU     the front end (its own battle behind it)"
const FILE := "play_2026-12-26_23-55-00.log"
var _failed := 0


func _init() -> void:
	var blue := START % ["BLUE (you) v RED", "hosting VERSUS"]
	var red := START % ["BLUE v RED (you)", "joined VERSUS"]
	_result("win by tickets", [red, "0:30:00.000  MATCH    over  RED wins: BLUE has run out of tickets  (you won)  after 19:05"], "won")
	_result("rival surrenders", [red, "0:30:00.000  MATCH    over  RED wins: BLUE forfeited the match  (you won)  after 19:05"], "won")
	_result("defeat", [blue, "0:30:00.000  MATCH    over  RED wins: the enemy's army is broken  (you lost)  after 19:05"], "lost")
	_result("player surrenders", [blue, "0:29:00.000  MENU     FORFEIT", "0:30:00.000  MATCH    over  RED wins: BLUE forfeited the match  (you lost)  after 19:05"], "surrendered")
	_result("teammate surrenders", [blue, "0:30:00.000  MATCH    over  RED wins: BLUE forfeited the match  (you lost)  after 19:05"], "lost")
	_result("nobody wins", [blue, "0:30:00.000  MATCH    over  nobody wins: time is up  after 19:05"], "drawn")
	_result("quit to the menu", [blue, "0:39:00.000  MENU     QUIT TO MAIN MENU", FRONT], "left")
	_result("game closed", [blue, "0:39:00.000  LOG      closed"], "left")
	_result("host lost", [blue, FRONT], "cut")
	_result("log cut short", [blue], "cut")
	_equal("match still being played", History.parse(FILE, blue, true).size(), 0)
	_equal("sandbox", History.parse(FILE, blue.replace("RTS", "BATTLE SANDBOX") + "\n" + FRONT, false).size(), 0)
	_equal("spectating", History.parse(FILE, START % ["BLUE v RED", "single player, spectating"] + "\n" + FRONT, false).size(), 0)

	var m: Dictionary = History.parse(FILE, red + "\n0:30:00.000  MATCH    over  RED wins: BLUE forfeited the match  (you won)  after 1:19:05", false)[0]
	_equal("date after midnight", m.date, "2026-12-27 00:05")
	_equal("long duration", m.seconds, 4745)
	_equal("map", m.style, "WINTER")
	_equal("online", m.online, true)
	_equal("co-op is not online", History.parse(FILE, START % ["BLUE (you) v RED", "joined CO-OP"] + "\n" + FRONT, false)[0].online, false)

	_stored(blue, red)
	print("match history: %s" % ("all passed" if _failed == 0 else "%d FAILED" % _failed))
	quit(1 if _failed else 0)


## El historial conserva lo que el juego borra, no repite partidas y no pierde un archivo dañado.
func _stored(blue: String, red: String) -> void:
	var logs := "user://test_logs"
	var store := "user://test_store/partidas.json"
	DirAccess.make_dir_recursive_absolute(logs)
	for path in [store, store + ".roto", logs + "/play_2026-12-25_10-00-00.log", logs + "/play_2026-12-26_10-00-00.log"]:
		DirAccess.remove_absolute(path)
	_write(logs + "/play_2026-12-25_10-00-00.log", red + "\n0:30:00.000  MATCH    over  RED wins: BLUE has run out of tickets  (you won)  after 19:05")
	_write(logs + "/play_2026-12-26_10-00-00.log", blue)
	var h := History.new(logs, store)
	_equal("old matches are not news", h.update().size(), 0)
	_equal("old match kept", h.matches.size(), 1)
	_write(logs + "/play_2026-12-26_10-00-00.log", blue + "\n0:30:00.000  MATCH    over  RED wins: BLUE has run out of tickets  (you lost)  after 19:05")
	_equal("match just finished", h.update().size(), 1)
	_equal("reported once", h.update().size(), 0)
	DirAccess.remove_absolute(logs + "/play_2026-12-25_10-00-00.log")
	h = History.new(logs, store)
	h.update()
	_equal("survives deleted logs", h.matches.size(), 2)
	_equal("percentage", h.totals(true).percent, 50)
	_equal("no matches against the AI", h.totals(false).percent, -1)
	_write(store, "{broken")
	h = History.new(logs, store)
	_equal("damaged file kept aside", FileAccess.file_exists(store + ".roto"), true)


func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _result(what: String, lines: Array, expected: String) -> void:
	var found := History.parse(FILE, "\n".join(lines), false)
	_equal(what, found[0].result if found.size() == 1 else "%d matches" % found.size(), expected)


func _equal(what: String, got: Variant, expected: Variant) -> void:
	if got != expected:
		_failed += 1
		print("FAILED %s: got %s, expected %s" % [what, got, expected])
