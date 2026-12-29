extends SceneTree
## Pruebas del historial de partidas. Se ejecutan con: node tools/check-features.js

const History := preload("res://defilade_zh/match_history.gd")
const View := preload("res://defilade_zh/match_history_view.gd")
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

	var people := '0:09:00.000  PRINT    [net] ...2v2: humans [true, true], forces [2, 2], the general\'s seats [], PvP'
	_equal("only people is PvP", _online([people, blue, FRONT]), true)
	_equal("room against the AI is PvE", _online([people.replace("true, true", "true, false").replace("[]", '["e1", "e2"]'), blue, FRONT]), false)
	_equal("a bot beside people is PvE", _online([people.replace("[]", '["w2"]'), blue, FRONT]), false)
	_equal("a Fronts bot is PvE", _online([people.replace("the general's seats []", 'bots\' seats ["w2"]'), blue, FRONT]), false)
	_equal("three sides with a bot is PvE", _online([people.replace("2v2", "1v1v1").replace("true, true", "true, true, false"), blue, FRONT]), false)
	_equal("bots of an earlier room are forgotten", History.parse(FILE, "\n".join([people.replace("[]", '["w2"]'), blue, FRONT, people, blue, FRONT]), false).back().online, true)
	_equal("own side", m.side + " v " + m.enemy, "RED v BLUE")
	_casualties()
	_card_gives_way_to_patch_notes()
	_statistics()
	_stored(blue, red)
	print("match history: %s" % ("all passed" if _failed == 0 else "%d FAILED" % _failed))
	quit(1 if _failed else 0)


func _card_gives_way_to_patch_notes() -> void:
	var view := View.new()
	var notes := PatchNotes.new()
	view._page = Control.new()
	view._card = PanelContainer.new()
	view._notes = notes
	notes.opened = true
	view._process(0.0)
	_equal("card hidden while the patch notes are open", view._card.visible, false)
	notes.opened = false
	view._process(0.0)
	_equal("card back once they close", view._card.visible, true)
	for n: Node in [view._page, view._card, notes, view]:
		n.free()


class PatchNotes extends Control:
	var opened := false

	func is_open() -> bool:
		return opened


func _casualties() -> void:
	var twins := START % ["BLUE (you) v BLUE II (BLUE)", "single player"]
	var fight := "\n".join(["0:09:00.000  PRINT    [net] ...2v2: humans [true, true], forces [2, 2]", twins,
		"0:11:00.000  KILLED   BLUE RIFLEMAN (dead) at -1,2", "0:12:00.000  KILLED   BLUE II MEDIC (dead) at 1,2",
		"0:12:00.000  KILLED   BLUE II MEDIC (dead) at 1,2", "0:13:00.000  KNOCKED  BLUE II TRUCK (knocked out) at 1,2  by BLUE M2A2",
		"0:30:00.000  MATCH    over  BLUE wins: BLUE II has run out of tickets  (you won)  after 19:05", "0:31:00.000  KILLED   BLUE II MEDIC (dead) at 1,2"])
	var m: Dictionary = History.parse(FILE, fight, false)[0]
	_equal("casualties of twin armies", [m.kills, m.deaths, m.vehicles_destroyed, m.vehicles_lost], [2, 1, 1, 0])
	_equal("second army of the same side", m.enemy, "BLUE")
	_equal("team size", m.teams, "2v2")
	_equal("no casualty data", History.parse(FILE, twins + "\n" + FRONT, false)[0].kills, -1)


func _statistics() -> void:
	var list := []
	for r in [["won", 10, 5], ["won", -1, -1], ["surrendered", 0, 90], ["won", 20, 5], ["lost", 0, 10], ["cut", 9, 9], ["left", -1, -1], ["drawn", 9, 9], ["lost", 0, 0]]:
		list.append({"result": r[0], "kills": r[1], "deaths": r[2], "seconds": 60, "side": "BLUE" if r[0] == "won" else "RED"})
	var t := History.stats(list)
	_equal("wins and defeats", [t.won, t.lost, t.surrendered, t.left], [3, 2, 1, 1])
	_equal("surrendering and leaving are defeats", t.defeats, 4)
	_equal("win ratio", t.win_ratio, 0.75)
	_equal("win percentage", t.win_percent, 43)
	_equal("kill ratio leaves cut and drawn matches out", [t.kills, t.deaths], [30, 110])
	_equal("surrendering ends a streak and leaving extends a bad one", [t.streak, t.best_streak], [-3, 2])
	_equal("time", t.seconds, 420)
	_equal("ratio without defeats", History.ratio(3, 0), 3.0)
	_equal("no matches", History.stats([]).win_ratio, 0.0)
	_equal("by side", History.stats_by(list, "side").map(func(r: Dictionary) -> String: return "%s %d-%d" % [r.value, r.won, r.defeats]), ["RED 0-4", "BLUE 3-0"])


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
	h.update()
	_equal("old matches are not news", h.unseen(), {})
	_equal("old match kept", h.matches.size(), 1)
	_write(logs + "/play_2026-12-26_10-00-00.log", blue + "\n0:30:00.000  MATCH    over  RED wins: BLUE has run out of tickets  (you lost)  after 19:05")
	h.update()
	_equal("match just finished", h.unseen().get("result"), "lost")
	h = History.new(logs, store)
	h.update()
	_equal("still news after closing the game too soon", h.unseen().get("result"), "lost")
	h.mark_seen()
	_equal("seen once", h.unseen(), {})
	h = History.new(logs, store)
	h.update()
	_equal("seen matches stay seen", h.unseen(), {})
	DirAccess.remove_absolute(logs + "/play_2026-12-25_10-00-00.log")
	h = History.new(logs, store)
	h.update()
	_equal("survives deleted logs", h.matches.size(), 2)
	_equal("online matches", h.played(true).size(), 2)
	_equal("matches against the AI", h.played(false).size(), 0)
	_equal("only plain data is stored", h.matches[0].keys().any(func(k: String) -> bool: return k.begins_with("_")), false)
	_split_battle(logs)
	_write(store, "{broken")
	h = History.new(logs, store)
	_equal("damaged file kept aside", FileAccess.file_exists(store + ".roto"), true)


## La batalla en su propio proceso: las bajas se toman del registro que empezó a la vez y con el mismo mapa.
func _split_battle(logs: String) -> void:
	var store := "user://test_store/split.json"
	var start := START % ["BLUE (you) v RED", "hosting VERSUS, the battle in its own process"]
	var over := "\n0:30:00.000  MATCH    over  RED wins: BLUE has run out of tickets  (you lost)  after 19:05"
	var killed := "\n0:11:00.000  KILLED   RED RIFLEMAN (dead) at 1,2"
	DirAccess.remove_absolute(store)
	_write(logs + "/play_2026-12-27_10-00-00.log", start + over)
	_write(logs + "/play_2026-12-27_10-09-20_battle.log", start + killed + over)
	_write(logs + "/play_2026-12-27_12-00-00_battle.log", start + killed + killed + over)
	var h := History.new(logs, store)
	h.update()
	_equal("casualties from the battle's own log", [h.matches.back().kills, h.matches.back().deaths], [1, 0])


func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _online(lines: Array) -> bool:
	return History.parse(FILE, "\n".join(lines), false)[0].online


func _result(what: String, lines: Array, expected: String) -> void:
	var found := History.parse(FILE, "\n".join(lines), false)
	_equal(what, found[0].result if found.size() == 1 else "%d matches" % found.size(), expected)


func _equal(what: String, got: Variant, expected: Variant) -> void:
	if got != expected:
		_failed += 1
		print("FAILED %s: got %s, expected %s" % [what, got, expected])
