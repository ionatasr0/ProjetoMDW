class_name OrionBrain
extends RefCounted
## Inteligência local do Orion (sem internet): análise de objetos, humor, falas por regras,
## dicas progressivas de enigmas, bateria e relatório ambiental.
## Estado persistente vive em Game.orion (salvo junto com a campanha).
##
## Integração futura com IA: atribua `responder` a um Callable(topic: String, context: Dictionary) -> String.
## Se ele devolver texto vazio (ou não existir), o Orion usa as respostas locais. O jogo nunca depende dele.

const MOOD_EXPRESSION := {
	"rest": 0, "happy": 1, "curious": 2, "worried": 3, "alert": 4,
	"confused": 5, "processing": 6, "sad": 7,
}
const MOOD_NAMES := {
	"rest": "Repouso", "happy": "Feliz", "curious": "Curioso", "worried": "Preocupado",
	"alert": "Alerta", "confused": "Confuso", "processing": "Processando", "sad": "Triste",
}
const SCAN_COST := 4.0          ## % de bateria por análise
const CONTROL_DRAIN := 1.2      ## % por segundo no controle direto
const RECHARGE := 0.4           ## % por segundo voando ao lado do jogador
const LOW_BATTERY := 15.0

var responder: Callable = Callable()
var _last_said: Dictionary = {}   ## gatilho -> segundos (relógio do jogo real)
var _last_line: Dictionary = {}   ## gatilho -> índice da última fala


static func expression_for(mood: String) -> int:
	return int(MOOD_EXPRESSION.get(mood, 1))


func state() -> Dictionary:
	if not Game.orion.has("hints"):
		Game.orion["hints"] = {}
	if not Game.orion.has("battery"):
		Game.orion["battery"] = 100.0
	return Game.orion


func battery() -> float:
	return float(state()["battery"])


func set_mood(mood: String) -> void:
	state()["mood"] = mood
	Events.orion_mood.emit(mood)


func mood() -> String:
	return str(state().get("mood", "rest"))


func drain(amount: float) -> void:
	state()["battery"] = clampf(battery() - amount, 0.0, 100.0)


func recharge(seconds: float) -> void:
	state()["battery"] = clampf(battery() + RECHARGE * seconds, 0.0, 100.0)


# ------------------------------------------------------------------ análise

## Ficha do que pode ser analisado. kind: "item", "machine" ou "target" (scan_targets.json).
static func info(kind: String, id: String) -> Dictionary:
	match kind:
		"item":
			var it: Dictionary = DB.items.get(id, {})
			if it.is_empty():
				return {}
			return {"name": str(it.get("name", id)), "kind": "objeto", "area": str(it.get("area", "")),
				"fragments": 1, "analysis": str(it.get("analysis", it.get("desc", ""))),
				"risk": "", "mood": "curious"}
		"machine":
			var m: Dictionary = DB.machines.get(id, {})
			if m.is_empty():
				return {}
			return {"name": str(m.get("name", id)), "kind": "equipamento", "area": str(m.get("area", "")),
				"fragments": 1, "analysis": str(m.get("desc", "")), "risk": "", "mood": "processing"}
		"enemy":
			var en: Dictionary = DB.enemies.get(id, {})
			if en.is_empty():
				return {}
			var weak := {"back": "costas", "head": "cabeça", "electric": "choque elétrico"}
			return {"name": str(en.get("name", id)), "kind": "ameaça", "area": "biologia" if str(en.get("body", "")) == "human" else "eletronica",
				"fragments": 1, "analysis": str(en.get("analysis", en.get("desc", ""))),
				"risk": "Ponto fraco: %s. Dano %d, vida %d." % [weak.get(str(en.get("weak", "")), "?"), int(en.get("damage", 0)), int(en.get("health", 0))],
				"mood": "alert"}
		"target":
			var t: Dictionary = DB.scan_targets.get(id, {})
			if t.is_empty():
				return {}
			var out := t.duplicate()
			out["name"] = str(t.get("name", id))
			return out
	return {}


## Analisa algo. Na primeira vez registra a descoberta e dá fragmentos de conhecimento.
## Retorna {ok, new, name, kind, area, fragments, analysis, risk, mood, reason}.
func analyze(kind: String, id: String) -> Dictionary:
	var d := info(kind, id)
	if d.is_empty():
		return {"ok": false, "reason": "desconhecido"}
	if battery() < SCAN_COST:
		return {"ok": false, "reason": "bateria"}
	drain(SCAN_COST)
	var is_new: bool = Game.knowledge.discover(kind, id, Game.day)
	var frags := 0
	if is_new:
		frags = int(d.get("fragments", 1))
		if frags > 0 and str(d.get("area", "")) != "":
			Game.knowledge.add_fragments(str(d["area"]), frags, "análise do Orion")
		if d.has("document"):
			Game.read_document(str(d["document"]))
	Events.scanned.emit(kind, id)
	AudioManager.play_sfx("orion_scan")
	var res := d.duplicate()
	res["ok"] = true
	res["new"] = is_new
	res["fragments"] = frags
	set_mood(str(d.get("mood", "curious")))
	return res


## Lista de descobertas analisadas pelo Orion, mais recentes primeiro.
static func discoveries() -> Array:
	var out: Array = []
	for key: String in Game.knowledge.discoveries:
		var parts := key.split(":", true, 1)
		if parts.size() != 2 or parts[0] == "document":
			continue
		var d := info(parts[0], parts[1])
		if d.is_empty():
			continue
		d["key"] = key
		d["day"] = int((Game.knowledge.discoveries[key] as Dictionary).get("day", 0))
		out.append(d)
	out.reverse()
	return out


# ------------------------------------------------------------------ falas

## Fala contextual por gatilho (orion_lines.json), respeitando o intervalo mínimo.
## Retorna a fala (vazia se ainda em espera). Emite Events.orion_say.
func say(trigger: String, now_s: float = -1.0, emit: bool = true) -> String:
	var t: Dictionary = DB.orion_lines.get(trigger, {})
	var lines: Array = t.get("lines", [])
	if lines.is_empty():
		return ""
	if now_s < 0.0:
		now_s = Time.get_ticks_msec() / 1000.0
	var cd := float(t.get("cooldown", 0))
	if _last_said.has(trigger) and now_s - float(_last_said[trigger]) < cd:
		return ""
	_last_said[trigger] = now_s
	var idx := randi() % lines.size()
	if lines.size() > 1 and idx == int(_last_line.get(trigger, -1)):
		idx = (idx + 1) % lines.size()
	_last_line[trigger] = idx
	var line := str(lines[idx])
	var m := str(t.get("mood", "happy"))
	set_mood(m)
	if emit:
		Events.orion_say.emit(line, m)
	return line


## Pergunta livre ao Orion (comunicação). Local por padrão; IA opcional via `responder`.
func ask(topic: String) -> String:
	if responder.is_valid():
		var r: Variant = responder.call(topic, {"day": Game.day, "hour": Game.hour, "mood": mood()})
		if r is String and str(r) != "":
			return str(r)
	match topic:
		"ambiente":
			return environment_report()
		"missao":
			var q: String = Game.quests.tracked
			if q != "" and DB.quests.has(q):
				return "Nosso foco agora: %s." % str(DB.quests[q].get("title", q))
			return "Sem missão ativa. Que tal explorar?"
		"bateria":
			return "Bateria em %d%%." % int(battery())
	return "Ainda não sei responder isso. Minha memória está voltando aos poucos."


# ------------------------------------------------------------------ enigmas

## Próxima dica do enigma. Nunca entrega a resposta: depois da última, só encoraja.
func hint(puzzle_id: String) -> String:
	var p: Dictionary = DB.puzzles.get(puzzle_id, {})
	var hints: Array = p.get("hints", [])
	var used: Dictionary = state()["hints"]
	var n := int(used.get(puzzle_id, 0))
	if n < hints.size():
		used[puzzle_id] = n + 1
		set_mood("curious")
		return str(hints[n])
	return say("hint_exhausted", -1.0, false)


func hints_used(puzzle_id: String) -> int:
	return int((state()["hints"] as Dictionary).get(puzzle_id, 0))


## Recompensa comum de enigma resolvido (flag, fragmentos, itens). Retorna false se já estava resolvido.
func reward_puzzle(puzzle_id: String) -> bool:
	var p: Dictionary = DB.puzzles.get(puzzle_id, {})
	var flag := str(p.get("flag", "puzzle_" + puzzle_id))
	if Game.get_flag(flag):
		return false
	Game.set_flag(flag)
	# menos dicas usadas = mais conhecimento (mínimo 1)
	var bonus := maxi(1, 2 - hints_used(puzzle_id))
	if str(p.get("area", "")) != "":
		Game.knowledge.add_fragments(str(p["area"]), bonus, "enigma")
	var rw: Dictionary = p.get("reward", {})
	for it: String in rw:
		Game.inventory.add(it, int(rw[it]))
	Game.knowledge.discover("puzzle", puzzle_id, Game.day)
	Events.puzzle_solved.emit(puzzle_id)
	say("puzzle_solved", -1.0)
	return true


# ------------------------------------------------------------------ ambiente e riscos

func environment_report() -> String:
	var parts: PackedStringArray = []
	parts.append("Dia %d, %s. Tempo: %s." % [Game.day, Game.time_string(), Game.weather])
	if Game.is_night():
		parts.append("Está escuro: a visibilidade cai e é mais seguro ficar perto de luz.")
	var s := Game.survival
	if s:
		if float(s.contamination) > 30.0:
			parts.append("Contaminação alta (%d%%). Procure descontaminação." % int(s.contamination))
		if float(s.thirst) < 30.0:
			parts.append("Você está desidratando. Beba água.")
		if float(s.hunger) < 30.0:
			parts.append("Você precisa comer.")
	if battery() < LOW_BATTERY:
		parts.append("Minha bateria está baixa (%d%%)." % int(battery()))
	if parts.size() == 1:
		parts.append("Nenhum risco imediato detectado.")
	return " ".join(parts)
