extends Node
## Salvamento: múltiplos slots, autosave, quicksave, versionamento, checksum,
## escrita atômica (arquivo temporário + renomear) e backup (.bak) contra corrupção.

const SAVE_VERSION := 1
const DIR := "user://saves"
const SLOTS: Array[String] = ["auto", "quick", "slot1", "slot2", "slot3"]
const SLOT_NAMES := {"auto": "Automático", "quick": "Rápido", "slot1": "Espaço 1", "slot2": "Espaço 2", "slot3": "Espaço 3"}

var last_error: String = ""


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)


func slot_path(slot: String) -> String:
	return "%s/%s.json" % [DIR, slot]


func save_game(slot: String) -> bool:
	if not Game.active_session:
		last_error = "Nenhuma sessão ativa."
		return false
	Events.before_save.emit()  # o mundo sincroniza posição do jogador, veículos etc.
	var payload := {
		"version": SAVE_VERSION,
		"game_version": str(ProjectSettings.get_setting("application/config/version", "0.0.0")),
		"timestamp": Time.get_unix_time_from_system(),
		"meta": {
			"chapter": Game.quests.chapter,
			"region": str(Game.world.get("region", "")),
			"day": Game.day,
			"hour": Game.hour,
			"playtime": Game.playtime,
			"character": Game.party.active_id,
			"difficulty": Game.difficulty_id,
			"quest": str(DB.quests.get(Game.quests.tracked, {}).get("title", "")),
		},
		"game": Game.to_dict(),
	}
	var body := JSON.stringify(payload)
	var wrapper := JSON.stringify({"checksum": body.sha256_text(), "data": body})
	var ok := _atomic_write(slot_path(slot), wrapper)
	if ok:
		if slot != "auto" and slot != "quick":
			Game.current_slot = slot
		Events.game_saved.emit(slot)
	return ok


func _atomic_write(path: String, text: String) -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		last_error = "Falha ao escrever: %s" % error_string(FileAccess.get_open_error())
		push_error("[Save] " + last_error)
		return false
	f.store_string(text)
	f.flush()
	f.close()
	# valida o temporário antes de substituir
	if _read_wrapper(tmp).is_empty():
		last_error = "Verificação do arquivo temporário falhou."
		return false
	var dir := DirAccess.open(DIR)
	if dir == null:
		last_error = "Diretório de saves inacessível."
		return false
	var fname := path.get_file()
	if dir.file_exists(fname):
		if dir.file_exists(fname + ".bak"):
			dir.remove(fname + ".bak")
		dir.rename(fname, fname + ".bak")
	var err := dir.rename(fname + ".tmp", fname)
	if err != OK:
		last_error = "Falha ao renomear: %s" % error_string(err)
		return false
	return true


## Lê e valida um arquivo; retorna {} se corrompido.
func _read_wrapper(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var text := FileAccess.get_file_as_string(path)
	var j := JSON.new()
	if j.parse(text) != OK or typeof(j.data) != TYPE_DICTIONARY:
		return {}
	var w: Dictionary = j.data
	var body := str(w.get("data", ""))
	if body.sha256_text() != str(w.get("checksum", "")):
		push_warning("[Save] checksum inválido: " + path)
		return {}
	var j2 := JSON.new()
	if j2.parse(body) != OK or typeof(j2.data) != TYPE_DICTIONARY:
		return {}
	return j2.data


func read_slot(slot: String) -> Dictionary:
	var d := _read_wrapper(slot_path(slot))
	if d.is_empty():
		d = _read_wrapper(slot_path(slot) + ".bak")
		if not d.is_empty():
			push_warning("[Save] usando backup para " + slot)
	if d.is_empty():
		return {}
	return migrate(d)


## Migração de versões antigas de save.
func migrate(d: Dictionary) -> Dictionary:
	var v := int(d.get("version", 0))
	if v < 1:
		# v0 (pré-lançamento) não tinha meta
		if not d.has("meta"):
			d["meta"] = {}
		d["version"] = 1
	return d


func load_game(slot: String) -> bool:
	var d := read_slot(slot)
	if d.is_empty():
		last_error = "Save inexistente ou corrompido."
		return false
	Game.load_from_dict(d.get("game", {}))
	if slot != "auto" and slot != "quick":
		Game.current_slot = slot
	Events.game_loaded.emit(slot)
	return true


func has_save(slot: String) -> bool:
	return not read_slot(slot).is_empty()


func slot_meta(slot: String) -> Dictionary:
	var d := read_slot(slot)
	if d.is_empty():
		return {}
	var m: Dictionary = d.get("meta", {})
	m["timestamp"] = d.get("timestamp", 0)
	return m


func most_recent_slot() -> String:
	var best := ""
	var best_t := -1.0
	for s in SLOTS:
		var m := slot_meta(s)
		if m.is_empty():
			continue
		if float(m.get("timestamp", 0)) > best_t:
			best_t = float(m["timestamp"])
			best = s
	return best


func delete_slot(slot: String) -> void:
	var dir := DirAccess.open(DIR)
	if dir == null:
		return
	for suffix in ["", ".bak", ".tmp"]:
		var f: String = slot + ".json" + suffix
		if dir.file_exists(f):
			dir.remove(f)


func describe(slot: String) -> String:
	var m := slot_meta(slot)
	if m.is_empty():
		return "%s — vazio" % SLOT_NAMES.get(slot, slot)
	var dt := Time.get_datetime_string_from_unix_time(int(m.get("timestamp", 0)), true)
	return "%s — Cap. %d · %s · Dia %d · %s" % [
		SLOT_NAMES.get(slot, slot), int(m.get("chapter", 1)), DB.region_name(str(m.get("region", ""))),
		int(m.get("day", 1)), dt]
