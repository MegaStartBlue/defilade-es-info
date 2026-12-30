extends SceneTree
## Sentences seen wrong or in English in real matches, read with the mod's own texts and rules.

const Translator := preload("res://defilade_zh/translator.gd")
const CARD := &"scripts/ui/dossier.gdc"
const SHOUT := &"scripts/ui/bubble_glass.gdc"
## A soldier's shout is put together by the game from pieces, or arrives whole from another player.
const PIECES := {
	"{DIR}=LEFT": "A LA IZQUIERDA",
	"{DIR}=RIGHT": "A LA DERECHA",
	"{SIDE}=LEFT": "IZQUIERDA",
	"{ALT}=RIGHT": "DERECHA",
	"{PLACE}=BY THE WRECK": "JUNTO A LOS RESTOS",
}
const SHOUTS := {
	"FRONT LEFT! BY THE WRECK!": "¡DELANTE A LA IZQUIERDA! ¡JUNTO A LOS RESTOS!",
	"RIGHT! IN THE WINDOW!": "¡A LA DERECHA! ¡EN LA VENTANA!",
	"ENEMY RIGHT! 65 METRES!": "¡ENEMIGO A LA DERECHA! ¡A 65 METROS!",
	"CONTACT LEFT! 80 METRES, BY THE WRECK!": "¡CONTACTO A LA IZQUIERDA! ¡A 80 METROS, JUNTO A LOS RESTOS!",
	"CONTACT FRONT RIGHT!": "¡CONTACTO DELANTE A LA DERECHA!",
	"MARTIN, GO LEFT! USE THE WALLS!": "¡MARTIN, VE POR LA IZQUIERDA! ¡USAD LOS MUROS!",
	"¡CONTACTO A LAS UNO, A 90 METROS!": "¡CONTACTO A LA UNA, A 90 METROS!",
	"¡NUEVO CONTACTO A LAS UNO!": "¡NUEVO CONTACTO A LA UNA!",
	"NO, NO, NO... LINDQVIST!": "NO, NO, NO... ¡LINDQVIST!",
	"NO, NO, NO... ¡LINDQVIST!": "",
}
const CARD_TEXTS := {
	"PRICE": "",
	"Promoted to SERGEANT": "Ascendido a SARGENTO",
	"Promoted to FIRST LIEUTENANT": "Ascendido a TENIENTE",
	"Put down a MEDEVAC at 400 m": "Abatió a un CAMILLERO a 400 m",
	"Put down a ROCKET": "Abatió a un LANZACOHETES",
	"Put down a RIFLEMAN at 7 m": "Abatió a un FUSILERO a 7 m",
	"SHEAF 22 m · 18 BOMBS": "HAZ 22 m · 18 BOMBAS",
	"SHEAF 22 m  18 BOMBS": "HAZ 22 m  18 BOMBAS",
	"YOUR OUTPOST  29 M, 35 AT LEAST": "TU PUESTO AV.  29 M, MÍNIMO 35",
	"NEEDS A SOLDIER": "FALTA SOLDADO",
}
## The army cap reads the same at every step; a longer one runs over its label.
const ARMY_CAPS := {
	"150 EACH · 300 TOTAL": "150 cada uno · 300 total",
	"175 EACH · 350 TOTAL": "175 cada uno · 350 total",
}
## Words the multiplayer page shows side by side, so they have to agree.
const MATCH_FOUND := {
	"1v1": "1v1",
	"SHOW": "VER",
	"The match runs on Smith's computer, about 13 ms from you.": "La partida se aloja en el ordenador de Smith, a unos 13 ms de ti.",
	"The match runs on Smith's computer.": "La partida se aloja en el ordenador de Smith.",
}
## The difficulty levels in the lobby; the literal wording of the two extremes runs over its label.
const DIFFICULTY_LEVELS := {
	"EXTREMELY EASY 25%": "FACILÍSIMO 25%",
	"VERY EASY 50%": "MUY FÁCIL 50%",
	"EASY 75%": "FÁCIL 75%",
	"NORMAL 100%": "NORMAL 100%",
	"HARD 150%": "DIFÍCIL 150%",
	"VERY HARD 200%": "MUY DIFÍCIL 200%",
	"BRUTAL 300%": "BRUTAL 300%",
	"EXTREMELY HARD 400%": "DIFICILÍSIMO 400%",
}
const LOBBY := "2v2v2, three sides, every one against the other two. Every player and every bot has his own supply. An open seat stays empty: add bots to a side, and click a bot to change its personality."

var _failed := 0


func _init() -> void:
	var translator := Translator.new()
	translator.load_bundle("res://defilade_zh/messages_es.json", "res://defilade_zh/patterns_es.json")
	for piece in PIECES:
		_equal(piece, translator._get_message(StringName(piece), &""), PIECES[piece])
	for text in SHOUTS:
		_equal(text, translator._get_message(StringName(text), SHOUT), SHOUTS[text])
	for text in CARD_TEXTS:
		_equal(text, translator._get_message(StringName(text), CARD), CARD_TEXTS[text])
	for text in ARMY_CAPS:
		_equal(text, translator._get_message(StringName(text), &""), ARMY_CAPS[text])
	for text in MATCH_FOUND:
		_equal(text, translator._get_message(StringName(text), &""), MATCH_FOUND[text])
	for text in DIFFICULTY_LEVELS:
		_equal(text, translator._get_message(StringName(text), &""), DIFFICULTY_LEVELS[text])
	_equal("lobby", translator._get_message(StringName(LOBBY), &""), "2v2v2, tres bandos enfrentados. Cada jugador y cada bot tiene sus propios suministros. Las plazas libres quedan vacías. Añade bots y haz clic en ellos para cambiar su personalidad.")
	print("real texts: %s" % ("all passed" if _failed == 0 else "%d FAILED" % _failed))
	quit(mini(_failed, 1))


func _equal(what: String, got: StringName, expected: String) -> void:
	if String(got) != expected:
		_failed += 1
		print("FAILED %s: got '%s', expected '%s'" % [what, got, expected])
