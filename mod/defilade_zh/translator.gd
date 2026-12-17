extends Translation
## 單一自訂 Translation：精確查表 -> 正則樣板 -> 除錯漏翻記錄，結果依 (ctx, 原文) 兩層快取。
## 只註冊這一個物件，避免 Godot 4 TranslationDomain 的 HashSet 查詢順序不確定。
## ctx 來源：
## - ""：Control 自動翻譯，依序查 ui -> script。
## - "scripts/<檔>.gdc"：.gdc 掛鉤送來的自繪文字，依序查逐檔 -> script -> ui。
## - 結尾 "#w"：自繪換行函式的輸入，結果在合法斷行點插入 U+200B（沒有譯文就用原文）。

const MAX_CACHE := 8192
const MAX_MISSES := 4096
const WRAP_SUFFIX := "#w"
const NO_START := "，。、？！；：」』）》】.,?!:;…—–·%％)]}”’"
const NO_END := "「『（《【([{“‘"
const WORD_CHARS := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_./+-',:"

var exact_default: Dictionary = {}       # msgid -> msgstr（ui）
var exact_ctx: Dictionary = {}           # "ctx\u0004msgid" -> msgstr（script 與逐檔 scripts/<檔>.gdc）
var patterns: Array = []                 # [{regex, replace, prefix, contains}]
var log_missing: bool = false
var calls := 0                           # 開發統計：_get_message 呼叫次數
var resolve_usec := 0                    # 開發統計：快取沒命中時解析花的微秒

var _pat_by_key: Dictionary = {}         # 樣板裡的英文單字 -> [樣板]
var _pat_rest: Array = []                # 沒有索引單字的樣板（每次都試）
var _cache: Dictionary = {}              # StringName ctx -> {StringName 原文 -> StringName 結果，&"" 表示沒有譯文}
var _cache_size := 0
var _misses: Dictionary = {}             # "ctx\t原文" -> 次數
var _skip_rx: RegEx = null
var _cjk_rx: RegEx = null
var _word_rx: RegEx = null
var _seg_rx: RegEx = null


func _init() -> void:
	_skip_rx = RegEx.new()
	# 過濾純數字、純符號、時間/版本/FPS 動態跳動字串，避免汙染漏翻記錄
	_skip_rx.compile("^([0-9\\s.,:/%+-]+|v[0-9]+\\.[0-9]+.*|.*\\bFPS\\b.*)$")
	_cjk_rx = RegEx.new()
	_cjk_rx.compile("[\\x{2e80}-\\x{9fff}\\x{ff00}-\\x{ffef}\\x{200b}]")
	_word_rx = RegEx.new()
	_word_rx.compile("[A-Za-z][A-Za-z']*")
	_seg_rx = RegEx.new()
	_seg_rx.compile("[.!?;:][ \\t\\n\\r\\f\\v]+")


func load_bundle(messages_path: String, patterns_path: String) -> bool:
	exact_default.clear()
	exact_ctx.clear()
	patterns.clear()
	_pat_by_key.clear()
	_pat_rest.clear()
	_cache.clear()
	_cache_size = 0
	_misses.clear()

	if not FileAccess.file_exists(messages_path):
		push_warning("[Defilade_zh] 找不到翻譯檔: " + messages_path)
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(messages_path))
	if not (parsed is Dictionary):
		push_warning("[Defilade_zh] 翻譯檔格式錯誤: " + messages_path)
		return false
	var ui_dict: Variant = parsed.get("ui", {})
	if ui_dict is Dictionary:
		for k in ui_dict:
			var v: String = String(ui_dict[k])
			if v == "":
				continue
			var ks := String(k)
			if ks.contains("\u0004"):
				exact_ctx[ks] = v
			else:
				exact_default[ks] = v

	if FileAccess.file_exists(patterns_path):
		var p_parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(patterns_path))
		if p_parsed is Array:
			for item in p_parsed:
				if not (item is Dictionary):
					continue
				var rx_src := String(item.get("regex", ""))
				var repl := String(item.get("replace", ""))
				if rx_src == "" or repl == "":
					continue
				var rx := RegEx.new()
				if rx.compile(rx_src) != OK:
					push_warning("[Defilade_zh] 略過無效樣板: " + rx_src)
					continue
				var pat := {
					"regex": rx,
					"replace": repl,
					"prefix": String(item.get("prefix", "")),
					"contains": String(item.get("contains", "")),
				}
				var idx := patterns.size()
				patterns.append(pat)
				var key := String(item.get("key", ""))
				if key == "":
					_pat_rest.append(idx)
				else:
					if not _pat_by_key.has(key):
						_pat_by_key[key] = []
					_pat_by_key[key].append(idx)
	return true


func _get_message(src_message: StringName, context: StringName) -> StringName:
	calls += 1
	_note_tip_text(src_message, context)
	var extra := _tip_extra(src_message)
	if extra != "":
		return StringName(_resolve(String(src_message), String(context)) + extra)
	var sub: Variant = _cache.get(context)
	if sub != null:
		var hit: Variant = sub.get(src_message)
		if hit != null:
			return hit
	var t0 := Time.get_ticks_usec()
	var res := _resolve(String(src_message), String(context))
	resolve_usec += Time.get_ticks_usec() - t0
	if sub == null or _cache_size >= MAX_CACHE:
		if _cache_size >= MAX_CACHE:
			_cache.clear()
			_cache_size = 0
		sub = {}
		_cache[context] = sub
	sub[src_message] = res
	_cache_size += 1
	return res


const TIP_TEXT_MIN_LENGTH := 40
var _whole_translations := {}


func _is_whole_translation(text: String) -> bool:
	if _whole_translations.is_empty():
		for spanish: Variant in exact_default.values():
			_whole_translations[str(spanish)] = true
		for spanish: Variant in exact_ctx.values():
			_whole_translations[str(spanish)] = true
	return _whole_translations.has(text)

## While a build card is hovered, ficha.gd names it here; long texts asked for meanwhile are candidates for its description.
## Only whole texts of the catalog count, English or the Spanish translation: the game translates a build card's description when it
## creates the card, and while it is hovered asks again only for the Spanish text and for its wrapped line pieces.
func _note_tip_text(src_message: StringName, context: StringName) -> void:
	if src_message.length() < TIP_TEXT_MIN_LENGTH:
		return
	if str(Engine.get_meta(&"defilade_es_tip_watch", "")) == "":
		return
	if _exact(String(src_message), String(context)) == "" and not _is_whole_translation(String(src_message)):
		return
	var card_name := str(Engine.get_meta(&"defilade_es_tip_watch", ""))
	if card_name == "":
		return
	var seen: Dictionary = Engine.get_meta(&"defilade_es_tip_seen", {})
	var text := String(src_message)
	if not seen.has(text):
		seen[text] = {}
	seen[text][card_name] = true
	Engine.set_meta(&"defilade_es_tip_seen", seen)


## While F2 is on, ficha.gd adds its figures and advice to the game's build-menu descriptions. Checked before the cache, which holds the plain text.
func _tip_extra(src_message: StringName) -> String:
	if not Engine.get_meta(&"defilade_es_tip_on", false):
		return ""
	var extras: Variant = Engine.get_meta(&"defilade_es_tip_extras", null)
	if not extras is Dictionary or extras.is_empty():
		return ""
	return str(extras.get(String(src_message), ""))


func _get_plural_message(
	src_message: StringName,
	src_plural_message: StringName,
	n: int,
	context: StringName
) -> StringName:
	var hit := _get_message(src_message if n == 1 else src_plural_message, context)
	if hit != &"":
		return hit
	return _get_message(src_message, context)


func _resolve(src: String, ctx: String) -> StringName:
	if src == "":
		return &""
	var wrap := ctx.ends_with(WRAP_SUFFIX)
	var file_ctx := ctx.trim_suffix(WRAP_SUFFIX) if wrap else ctx
	var out := _translate_text(src, file_ctx, 0)
	if out == "" and log_missing:
		_record_miss(src, file_ctx)
	if wrap:
		return StringName(wrap_breaks(out if out != "" else src))
	return StringName(out)


func _exact(src: String, ctx: String) -> String:
	if ctx == "":
		var v: Variant = exact_default.get(src)
		if v != null:
			return v
		return String(exact_ctx.get("script\u0004" + src, ""))
	var w: Variant = exact_ctx.get(ctx + "\u0004" + src)
	if w != null:
		return w
	if ctx.begins_with("scripts/"):
		w = exact_ctx.get("script\u0004" + src)
		if w != null:
			return w
	return String(exact_default.get(src, ""))


const MAPA_ES := {"WINTER":"INVIERNO","SUMMER":"VERANO","SPRING":"PRIMAVERA","AUTUMN":"OTOÑO","DESERT":"DESIERTO",
	"SNOW":"NIEVE","STEPPE":"ESTEPA","FOREST":"BOSQUE"," CITIES":" CIUDADES"," CITY":" CIUDAD"," TOWNS":" PUEBLOS"," TOWN":" PUEBLO",
	" RIVERS":" RÍOS"," RIVER":" RÍO"," HILLS":" COLINAS"," HILL":" COLINA"}


## Textos compuestos del mapa de Frentes, según linkdeb (Defilade_es beta12). Devuelve "" si no es uno de ellos.
func _texto_de_mapa(src: String, ctx: String) -> String:
	if src.contains(" KM · ") and src.get_slice(" · ",0) in ["WINTER","SUMMER","SPRING","AUTUMN","DESERT","SNOW","STEPPE","FOREST"]:
		var leyenda := src
		for palabra in MAPA_ES:
			leyenda = leyenda.replace(palabra,MAPA_ES[palabra])
		return leyenda.replace(".",",")
	if not ctx.begins_with("scripts/ui/campaign_"):
		return ""
	if src.begins_with("SIGHT ") and src.ends_with(" M"):
		return "VISIÓN " + src.substr(6)
	if src.ends_with("% AMMUNITION"):
		return src.trim_suffix(" AMMUNITION") + " MUNICIÓN"
	if src.ends_with(" FUEL/H") or src.ends_with(" FUEL"):
		return src.replace(" FUEL"," COMB.")
	if src.begins_with("+") and src.ends_with(" SUPPLY"):
		return src.trim_suffix(" SUPPLY") + " SUMIN."
	if src.begins_with("AIRFIELD") or src.begins_with("STRIP"):
		return src.replace("AIRFIELD","AERÓDROMO").replace("STRIP","PISTA").replace(" BEING LAID"," EN OBRAS").replace(" LOST"," PERDIDO" if src.begins_with("AIRFIELD") else " PERDIDA").replace(" AIR "," AIRE ")
	return ""


## 回傳譯文；沒有譯文回傳 ""。樣板 replace 裡的 $tN 表示第 N 組再翻一次（翻不到就用原文），
## $TN 也是再翻一次，但翻不到就整條樣板不套、改試下一條（scripts/patterns.py expand 同步）。
## 含 U+200B，或含中文而沒有英文單字時不試樣板（scripts/patterns.py skip_patterns 同步）：中文玩家名＋英文模板照試。
func _translate_text(src: String, ctx: String, depth: int, segment := false) -> String:
	if ctx in ["scripts/ui/after_action.gdc", "scripts/ui/aar_map.gdc"]:
		var relato := _informe_es(src)
		if relato != src:
			return relato
	if depth == 0 and _exact(src, ctx) == "":
		var mapa := _texto_de_mapa(src, ctx)
		if mapa != "":
			return mapa
	if src.begins_with("CODE  "):
		return "CÓDIGO  " + src.substr(6)
	if src.contains(" km · ") and src.contains(" · "):
		var campos := src.split(" · ")
		if campos[0] in ["Winter","Summer","Spring","Autumn","Desert","Snow","Steppe","Forest"]:
			for i in campos.size():
				if i == 0:
					campos[i] = str(exact_default.get(campos[i],campos[i]))
				elif campos[i].ends_with(" km"):
					campos[i] = campos[i].replace(".",",")
				else:
					var num := campos[i].get_slice(" ",0)
					if num.is_valid_int():
						var key := "%d" + campos[i].substr(num.length())
						campos[i] = str(exact_default.get(key,key)).replace("%d",num)
			return " · ".join(campos)
	var hit := _exact(src, ctx)
	if hit != "" or depth > 2 or patterns.is_empty():
		return hit
	if src.contains("\u200b") or (_cjk_rx.search(src) != null and _word_rx.search(src) == null):
		return hit
	# 先拼可完整翻譯的句子，避免「%s at %s. %s」等短樣板吞下整段教學。
	if depth <= 1 and not src.contains("\n") and src.contains(" "):
		var parts := _translate_sentences(src, ctx)
		if parts != "":
			return parts
	# 候選＝字串裡英文單字索引到的樣板＋沒有 key 的樣板，依清單順序試（scripts/patterns.py PatternSet 同步）
	var idx: Dictionary = {}
	for k in _pat_rest:
		idx[k] = true
	for wm in _word_rx.search_all(src):
		var cands: Variant = _pat_by_key.get(wm.get_string())
		if cands != null:
			for k in cands:
				idx[k] = true
	var order: Array = idx.keys()
	order.sort()
	for k in order:
		var out := _apply_pattern(patterns[k], src, ctx, depth, segment)
		if out != "":
			return out
	if depth == 0 and src.contains("\n"):
		return _translate_lines(src, ctx)
	return ""


## 長段落由幾段各自有譯文的句子拼成（字串串接中間夾三元運算、%s%s 接兩句）：在句尾標點後的空白切開，
## 優先接在已翻好的前段後，至少兩段都有譯文才回傳；段尾空白查不到時去掉再查、譯文後補回（scripts/patterns.py 同步）。
func _translate_sentences(src: String, ctx: String) -> String:
	var cuts: Array[int] = [0]
	for m in _seg_rx.search_all(src):
		cuts.append(m.get_end())
	if cuts[-1] != src.length():
		cuts.append(src.length())
	if cuts.size() < 3:
		return ""
	var best: Dictionary = {0: ""}
	for j in range(1, cuts.size()):
		for i in range(j - 1, -1, -1):
			if not best.has(i) or (i == 0 and j == cuts.size() - 1):
				continue
			var seg := src.substr(cuts[i], cuts[j] - cuts[i])
			var t := _translate_text(seg, ctx, 2, true)
			var core := seg.rstrip(" \t\n\r\f\v")
			if t == "" and core != seg:
				t = _translate_text(core, ctx, 2, true)
				if t != "":
					t += seg.substr(core.length())
			if t != "":
				best[j] = best[i] + t
				break
	return best.get(cuts.size() - 1, "")


## 多行文字（HUD 逐行拼出的 RichText）整段查不到時逐行查；拼接用的原字串多半帶結尾換行，先帶 \n 查。
## 至少一行有譯文才回傳，翻不到的行保留原文並記成漏翻（scripts/patterns.py PatternSet.resolve 同步）。
func _translate_lines(src: String, ctx: String) -> String:
	var lines := src.split("\n")
	var missed: PackedStringArray = []
	for i in lines.size():
		var ln := lines[i]
		if ln == "":
			continue
		var t := _translate_text(ln + "\n", ctx, 1).trim_suffix("\n")
		if t == "":
			t = _translate_text(ln, ctx, 1)
		if t != "":
			lines[i] = t
		else:
			missed.append(ln)
	if missed.size() == lines.size() - lines.count(""):
		return ""
	if log_missing:
		for ln in missed:
			_record_miss(ln, ctx)
	return "\n".join(lines)


func _apply_pattern(pat: Dictionary, src: String, ctx: String, depth: int, segment: bool) -> String:
	var pref: String = pat["prefix"]
	if pref != "" and not src.begins_with(pref):
		return ""
	var cont: String = pat["contains"]
	if cont != "" and not src.contains(cont):
		return ""
	var m: RegExMatch = (pat["regex"] as RegEx).search(src)
	if m == null:
		return ""
	var out: String = pat["replace"]
	for i in range(m.get_group_count(), 0, -1):
		var grp := m.get_string(i)
		var tk := "$t%d" % i
		if out.contains(tk):
			var t := _translate_text(grp, ctx, depth + 1)
			# 試切段落時，不能把未譯片段當成成功的斷點。
			if segment and grp != "" and t == "":
				return ""
			if t == "" and log_missing:
				_record_miss(grp, ctx)
			out = out.replace(tk, t if t != "" else grp)
		var rk := "$T%d" % i
		if out.contains(rk):
			var r := _translate_text(grp, ctx, depth + 1)
			if r == "":
				return ""
			out = out.replace(rk, r)
		out = out.replace("$%d" % i, grp)
	return out


## 在合法斷行點插入 U+200B：英文單字與佔位符不拆、空白黏在前一段、遵守中文避頭尾。
## 換行函式的 split(" ") 已被 patcher 改成 split("\u200b")，所以英文原文也要在空白後斷。
static func wrap_breaks(text: String) -> String:
	var parts := PackedStringArray()
	var i := 0
	var n := text.length()
	while i < n:
		var j := i + 1
		var ch := text[i]
		if WORD_CHARS.contains(ch):
			while j < n and WORD_CHARS.contains(text[j]):
				j += 1
		elif ch == " " or ch == "\t" or ch == "\n":
			while j < n and (text[j] == " " or text[j] == "\t" or text[j] == "\n"):
				j += 1
		var atom := text.substr(i, j - i)
		if parts.is_empty() or NO_START.contains(ch) or ch == " " or ch == "\t" or ch == "\n" \
				or NO_END.contains(parts[parts.size() - 1].right(1)):
			if parts.is_empty():
				parts.append(atom)
			else:
				parts[parts.size() - 1] += atom
		else:
			parts.append(atom)
		i = j
	return "\u200b".join(parts)


func _record_miss(src: String, ctx: String) -> void:
	if src.length() < 2 or _misses.size() >= MAX_MISSES:
		return
	if _skip_rx.search(src) != null or _cjk_rx.search(src) != null:
		return
	var k := ctx + "\t" + src
	_misses[k] = int(_misses.get(k, 0)) + 1


func flush_misses(out_path: String) -> void:
	if _misses.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(out_path.get_base_dir())
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	if f == null:
		return
	f.store_line("count\tctx\ttext")
	for k in _misses:
		var clean := String(k).replace("\n", "\\n")
		f.store_line("%d\t%s" % [int(_misses[k]), clean])
	f.close()


## Informe de batalla, de linkdeb (Defilade_es beta14).
const _FIJOS13 = {"The start": "Inicio", "The end": "Final", "First man down": "Primera baja", "Victory": "Victoria", "Defeat": "Derrota", "Draw": "Empate", "The longest shot": "Disparo más lejano", "Their longest shot": "Disparo rival más lejano", "The turn": "Punto de inflexión", "Brought back": "Rescate", "Their medic": "Sanitario rival", "A prisoner": "Prisionero", "A section wiped out": "Sección aniquilada", "Our attack": "Nuestro ataque", "Their attack": "Ataque enemigo", "Base lost": "Base perdida", "Their base": "Base enemiga", "FELL": "CAÍDO", "PROMOTED": "ASCENDIDO", "MUERTO EN COMBATE": "CAÍDO", "PROMOVIDO": "ASCENDIDO", "Walked away from a wreck": "Sobrevivió al siniestro", "From here they had fewer men standing than we did, and never caught up.": "Desde entonces mantuvimos la superioridad numérica.", "From here we had fewer men standing than they did, and never caught up.": "Desde entonces el enemigo mantuvo la superioridad numérica."}
const _REGLAS13 = [["\\bFRONTLINES\\b", "FRENTES"], ["\\bDEFENDER\\b", "DEFENSOR"], ["\\bSKIRMISH\\b", "ESCARAMUZA"], ["\\bWEST\\b", "OESTE"], ["\\bEAST\\b", "ESTE"], ["\\bREBELS\\b", "REBELDES"], ["\\bJAN\\b", "ENE"], ["\\bAPR\\b", "ABR"], ["\\bAUG\\b", "AGO"], ["\\bDEC\\b", "DIC"], ["\\bTin\\ Opener\\b", "Abrelatas"], [" v ", " CONTRA "], ["(\\d+ MIN \\d+)(?=\\s+·|$)", "$1 S"], ["^and (\\d+) more$", "y $1 más"], ["^([0-9]+) in (\\d+) seconds$", "$1 bajas en $2 s"], ["^(\\d+) of ours in (\\d+) seconds$", "$1 bajas propias en $2 s"], ["^Digger lost$", "Excavadora perdida"], ["^(.+) lost$", "$1 perdido"], ["^(?!Made |Rose to |A share )(.+) destroyed$", "$1 destruido"], ["^Their (.+) fell$", "Cayó $1 (rival)"], ["^(.+) fell$", "$1 cayó"], ["^(.+) contested$", "$1 en disputa"], ["^(.+) taken$", "$1 tomado"], ["Our (.+?) was knocked out, hit from (\\d+) m", "Un impacto desde $2 m inutilizó nuestro $1"], ["Our (.+?) was knocked out", "Perdimos nuestro $1"], ["Their (.+?) was knocked out", "El enemigo perdió su $1"], [", hit from (\\d+) m", ", por un impacto desde $1 m"], [" by ([^,.]+)'s crew", " a manos de la tripulación de $1"], [" by ", " a manos de "], [" was the first man down", " fue la primera baja"], ["The first man down was one of theirs, ", "La primera baja fue del enemigo, "], ["\\. The first man down\\.", ". Fue la primera baja."], ["The longest shot of the day\\.", "Fue el disparo más lejano del día."], [" of Squad (\\d+)", " del pelotón $1"], ["^(.+?) fell at (\\d+:\\d+)", "Cayó $1 a las $2"], [", an? (.+?), was killed", ", $1, murió"], [", was killed", ", murió"], [" He had ", " Había "], ["put down (\\d+) men in (\\d+) seconds", "abatió a $1 en $2 s"], ["put down (\\d+) of ours in (\\d+) seconds", "abatió a $1 de los nuestros en $2 s"], ["^Put down 1(?!\\d)", "Una baja"], ["^Put down (\\d+)", "$1 bajas"], [", the longest at (\\d+) m", ". Máx. $1 m"], ["Había put down (\\d+)", "Había abatido a $1"], ["We put down ", "Abatimos a "], [" put down (?!at )", " abatió a "], ["^Destroyed an? (.+) at (\\d+:\\d+)$", "$2 · Destruyó un $1"], ["^Brought (\\d+) (?:men|man) back$", "Rescató a $1"], ["^Took (\\d+) prisoners?$", "Capturas · $1"], ["^A share in (\\d+) vehicles? destroyed$", "Destrucciones compartidas · $1"], ["^(?:Made|Rose to) (.+?) at (\\d+:\\d+)", "$2 · Ascenso a $1"], [" in square (\\w+)", " en $1"], [", for a man put down at (\\d+) m", " por una baja a $1 m"], [", for putting a man down", " por una baja"], [", for a share in an? (.+?) destroyed", " por ayudar a destruir un $1"], [", for an? (.+?) destroyed", " por destruir un $1"], [", for bringing a man back", " por un rescate"], [", for bringing (.+?) back", " por rescatar a $1"], [", for taking a prisoner", " por hacer un prisionero"], [", for leading his section", " por dirigir su sección"], [", when a medic brought him back", " tras ser reanimado"], [", for his first man down", " por su 1.ª baja"], [", for his second man down", " por su 2.ª baja"], [", for his third man down", " por su 3.ª baja"], [", for his fourth man down", " por su 4.ª baja"], [", for his fifth man down", " por su 5.ª baja"], [", for his sixth man down", " por su 6.ª baja"], [", for his seventh man down", " por su 7.ª baja"], [", for his eighth man down", " por su 8.ª baja"], [", for his ninth man down", " por su 9.ª baja"], [", for his tenth man down", " por su 10.ª baja"], [", for his (\\d+)\\w* man down", " por su $1.ª baja"], [" (?:was made|rose to|made) ", " ascendió a "], ["'s crew destroyed ", " y su tripulación destruyeron "], [" and destroyed ", " y destruido "], ["Había destroyed ", "Había destruido "], [" destroyed ", " destruyó "], ["(Había | and )brought (\\d+) (?:men|man) back", "$1rescatado a $2"], ["(Había | and )taken (\\d+) prisoners?", "$1capturado a $2"], ["We began with (\\d+) men(.*?)\\. They began with (\\d+)(.*?)\\.", "Empezamos con $1 soldados$2. El rival, con $3$4."], ["We lost our hold on ", "Perdimos el control de "], ["Their hold on (.+?) was broken\\.", "El rival perdió el control de $1."], ["We lost our base", "Perdimos nuestra base"], ["Their base(.*?) fell\\.", "Cayó la base enemiga$1."], ["The last strike killed (\\d+) more of ours\\.", "El último ataque nos causó $1 bajas más."], ["The last strike killed (\\d+) more of theirs\\.", "El último ataque causó $1 bajas enemigas más."], [" (?:was lost|was wiped out)", " cayó"], [" was the last of it to fall", " fue el último en caer"], ["One of their ", "Una de sus unidades de "], ["One of theirs, ", "Un rival, "], [", one of theirs,", ", del bando rival,"], [" of theirs", " del enemigo"], [" of ours", " de los nuestros"], [" fell inside (\\d+) seconds", " cayeron en $1 s"], [" brought (\\d+) men back on their feet, the first", " reanimó a $1 soldados, el primero"], [" brought (.+?) back on his feet", " reanimó a $1"], [" took (\\d+) prisoners, the first", " hizo $1 prisioneros, el primero"], ["They took (.+?) prisoner", "El enemigo capturó a $1"], [" took (.+?) prisoner", " capturó a $1"], ["They took (\\S+) back", "El enemigo recuperó $1"], [" took (\\S+) back", " recuperó $1"], ["They took ", "El enemigo tomó "], [" took ", " tomó "], ["Our general sent ", "Nuestro general envió "], ["They massed ", "El enemigo concentró "], [" and attacked", " y atacó"], [" against ", " contra "], [" from ", " desde "], [" at our base", " en nuestra base"], [" at their base", " en la base enemiga"], [" at (\\d+:\\d+)", " a las $1"], [" at ", " en "], [" near ", " cerca de "], [" north-east of ", " al noreste de "], [" south-east of ", " al sureste de "], [" south-west of ", " al suroeste de "], [" north-west of ", " al noroeste de "], [" north of ", " al norte de "], [" south of ", " al sur de "], [" west of ", " al oeste de "], [" east of ", " al este de "], ["\\bThe\\ battle\\ began\\b", "Comenzó la batalla"], ["\\bWe\\ won\\b", "Vencimos"], ["\\bNobody\\ won\\b", "Empate"], ["\\bWe\\ lost\\ nobody\\b", "No sufrimos bajas"], ["\\bThey\\ lost\\ nobody\\b", "El rival no sufrió bajas"], ["\\bThey\\ lost\\b", "El rival perdió"], ["\\bWe\\ lost\\b", "Perdimos"], ["\\bA\\ man\\b", "Un soldado"], ["\\bone\\ of\\ ours\\b", "uno de los nuestros"], ["\\bTheir\\b", "Rival ·"], ["\\bSquad\\b", "Pel."], ["\\bSQUAD\\b", "PEL."], ["\\bPrivate\\ First\\ Class\\b", "soldado de 1.ª"], ["\\bStaff\\ Sergeant\\b", "sargento 1.º"], ["\\bMaster\\ Sergeant\\b", "sargento mayor"], ["\\bFirst\\ Sergeant\\b", "sargento primero"], ["\\bMladshiy\\ Serzhant\\b", "sargento menor"], ["\\bStarshiy\\ Serzhant\\b", "sargento mayor"], ["\\bSerzhant\\b", "sargento"], ["\\bYefreytor\\b", "cabo"], ["\\bRyadovoy\\b", "soldado"], ["\\bSergeant\\b", "sargento"], ["\\bCorporal\\b", "cabo"], ["\\bPrivate\\b", "soldado"], ["\\bLieutenant\\b", "teniente"], ["\\bCaptain\\b", "capitán"], ["\\bPRIVATE\\ FIRST\\ CLASS\\b", "SOLDADO DE 1.ª"], ["\\bSTAFF\\ SERGEANT\\b", "SARGENTO 1.º"], ["\\bMASTER\\ SERGEANT\\b", "SARGENTO MAYOR"], ["\\bFIRST\\ SERGEANT\\b", "SARGENTO PRIMERO"], ["\\bMLADSHIY\\ SERZHANT\\b", "SARGENTO MENOR"], ["\\bSTARSHIY\\ SERZHANT\\b", "SARGENTO MAYOR"], ["\\bSERZHANT\\b", "SARGENTO"], ["\\bYEFREYTOR\\b", "CABO"], ["\\bRYADOVOY\\b", "SOLDADO"], ["\\bSERGEANT\\b", "SARGENTO"], ["\\bCORPORAL\\b", "CABO"], ["\\bPRIVATE\\b", "SOLDADO"], ["\\bLIEUTENANT\\b", "TENIENTE"], ["\\bCAPTAIN\\b", "CAPITÁN"], ["\\bJR\\ SGT\\b", "Sgto. jr."], ["\\bSR\\ SGT\\b", "Sgto. my."], ["\\bSSG\\b", "Sgto. 1.º"], ["\\bSGT\\b", "Sgto."], ["\\bCPL\\b", "Cabo"], ["\\bPFC\\b", "Sdo. 1.ª"], ["\\bPVT\\b", "Sdo."], ["\\bSNIPER\\b", "FRANCOTIRADOR"], ["\\bDRONE\\ OP\\b", "OP. DE DRON"], ["\\bMEDEVAC\\b", "EVAC. MÉDICA"], ["\\bCREW\\b", "TRIPULANTE"], ["\\bSPOTTER\\b", "OBSERVADOR"], ["\\bROCKET\\b", "LANZACOHETES"], ["\\bRIFLE\\b", "FUSILERO"], ["\\bRIFLEMAN\\b", "FUSILERO"], ["\\bMEDIC\\b", "SANITARIO"], ["\\bSUPPORT\\b", "APOYO"], ["\\bENGINEER\\b", "ZAPADOR"], ["\\bMORTAR\\b", "MORTERO"], ["\\bPORTER\\b", "PORTEADOR"], ["\\bRECON\\b", "EXPLORACIÓN"], ["\\bATTACK\\b", "ASALTO"], ["\\bRIFLES\\b", "FUSILEROS"], ["\\bMORTARS\\b", "MORTEROS"], ["\\bSAPPERS\\b", "ZAPADORES"], ["\\bMG\\b", "AMETRALLADORA"], ["\\bDigger\\b", "la excavadora"], ["\\bmachine\\ gunner\\b", "ametrallador"], ["\\bsupport\\ gunner\\b", "tirador de apoyo"], ["\\brocket\\ man\\b", "lanzacohetes"], ["\\bdrone\\ operator\\b", "operador de dron"], ["\\bmedevac\\ crewman\\b", "sanitario"], ["\\btank\\ crewman\\b", "tripulante de carro"], ["\\bMANPADS\\ gunner\\b", "tirador MANPADS"], ["\\bATGM\\ gunner\\b", "tirador ATGM"], ["\\bATGM\\ loader\\b", "cargador ATGM"], ["\\bcrewman\\b", "tripulante"], ["\\bpilot\\b", "piloto"], ["\\brifleman\\b", "fusilero"], ["\\bmarksman\\b", "tirador selecto"], ["\\bmedic\\b", "sanitario"], ["\\bmortarman\\b", "sirviente de mortero"], ["\\bengineer\\b", "zapador"], ["\\bporter\\b", "porteador"], ["\\bsniper\\b", "francotirador"], ["\\bspotter\\b", "observador"], ["\\butility\\ vehicle\\b", "todoterreno"], ["\\bammo\\ truck\\b", "camión de munición"], ["\\bradar\\ truck\\b", "camión radar"], ["\\bair\\ defence\\ vehicle\\b", "vehículo antiaéreo"], ["\\bbridge\\ tank\\b", "carro lanzapuentes"], ["\\bland\\ drone\\b", "dron terrestre"], ["\\btruck\\b", "camión"], ["\\btank\\b", "carro"], ["\\btechnical\\b", "vehículo armado"], ["\\bvehicles\\b", "vehículos"], ["\\bvehicle\\b", "vehículo"], ["\\bmen\\b", "soldados"], ["\\bman\\b", "soldado"], ["\\band\\b", "y"], ["(?<!Ascenso )(?<!ascendió )\\b(?:an|a) (?=tripulante|operador|sanitario|piloto|fusilero|soldado|tirador|ametrallador|francotirador|zapador|observador|sirviente|porteador|lanzacohetes|cargador|vehículo|camión|carro|dron|todoterreno)", "un "], ["(destruyó|destruyeron|destruido) an? ", "$1 un "], ["(?:nuestro |su |un )la excavadora", "la excavadora"], ["por rescatar a (Sdo\\.|Cabo|Sgto\\.)", "por rescatar al $1"], ["^(Sgto\\.|Sdo\\.|Cabo)(.+) murió", "El $1$2 murió"], ["^El Sgto\\. (.+), tripulante, murió", "El sargento $1, tripulante, murió"], ["^El Cabo ", "El cabo "], ["^(?:El )?Sgto\\. (.+) cayó$", "Cayó el sargento $1"], ["^(Sgto\\.|Sdo\\.|Cabo)(.+) ascendió", "El $1$2 ascendió"], ["\\bAmmo\\ Truck\\b", "camión de munición"], ["\\bRadar\\ Truck\\b", "camión radar"], ["\\bTruck\\b", "camión"], ["\\bUtility\\ Vehicle\\b", "todoterreno"], ["\\bLand\\ Drone\\b", "dron terrestre"], ["\\bBridge\\ Tank\\b", "carro lanzapuentes"], ["\\bTechnical\\b", "vehículo armado"], ["\\bAir\\ Defence\\b", "vehículo antiaéreo"], ["\\banti\\-tank\\ teams\\b", "equipos anticarro"], ["\\brecon\\ teams\\b", "equipos de reconocimiento"], ["\\bmortar\\ teams\\b", "equipos de morteros"], ["\\bcrews\\b", "tripulaciones"], ["\\bsections\\b", "secciones"], ["\\bTank\\b", "carro"]]
var _rx13: Array[RegEx] = []
var _cache13 := {}

func _informe_es(src: String) -> String:
	if _FIJOS13.has(src):
		return _FIJOS13[src]
	if _cache13.has(src):
		return _cache13[src]
	if _rx13.is_empty():
		for regla in _REGLAS13:
			var rx := RegEx.new()
			rx.compile(regla[0])
			_rx13.append(rx)
	var s := src
	for i in _rx13.size():
		s = _rx13[i].sub(s, _REGLAS13[i][1], true)
	if _cache13.size() >= 4096:
		_cache13.clear()
	_cache13[src] = s
	return s
