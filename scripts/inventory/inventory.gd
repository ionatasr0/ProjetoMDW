class_name Inventory
extends RefCounted
## Inventário genérico orientado a dados. Usado pelo jogador, baús, porta-malas e estoques.
## Cada slot: {"id": String, "qty": int, "dur": float (-1 = sem durabilidade)}.

signal changed

var slots: Array = []
var max_slots: int = 30
var max_weight: float = 35.0
var emit_global: bool = false  # se true, dispara Events (inventário principal do jogador)


func _init(p_slots: int = 30, p_weight: float = 35.0) -> void:
	max_slots = p_slots
	max_weight = p_weight


static func item_weight(id: String) -> float:
	return float(DB.item(id).get("weight", 0.1))


static func stack_size(id: String) -> int:
	return int(DB.item(id).get("stack", 1))


static func max_durability(id: String) -> float:
	return float(DB.item(id).get("durability", -1))


func total_weight() -> float:
	var w := 0.0
	for s in slots:
		w += item_weight(s["id"]) * int(s["qty"])
	return w


func free_weight() -> float:
	return max_weight - total_weight()


func count(id: String) -> int:
	var c := 0
	for s in slots:
		if s["id"] == id:
			c += int(s["qty"])
	return c


func has(id: String, qty: int = 1) -> bool:
	return count(id) >= qty


func has_all(req: Dictionary) -> bool:
	for id in req:
		if count(id) < int(req[id]):
			return false
	return true


## Quantas unidades cabem por peso.
func can_fit(id: String, qty: int) -> int:
	var w := item_weight(id)
	if w <= 0.0:
		return qty
	return mini(qty, int(floor((free_weight() + 0.0001) / w)))


## Adiciona itens. Retorna quantidade que NÃO coube.
func add(id: String, qty: int = 1, dur: float = -2.0, ignore_weight: bool = false) -> int:
	if qty <= 0 or not DB.has_item(id):
		return qty
	var fit := qty if ignore_weight else can_fit(id, qty)
	var left := fit
	var stack := stack_size(id)
	if dur == -2.0:
		dur = max_durability(id)
	# completa pilhas existentes (somente itens sem durabilidade)
	if stack > 1 and dur < 0.0:
		for s in slots:
			if left <= 0:
				break
			if s["id"] == id and int(s["qty"]) < stack:
				var room: int = stack - int(s["qty"])
				var put: int = mini(room, left)
				s["qty"] = int(s["qty"]) + put
				left -= put
	while left > 0 and slots.size() < max_slots:
		var put2: int = mini(stack if dur < 0.0 else 1, left)
		slots.append({"id": id, "qty": put2, "dur": dur})
		left -= put2
	var added := fit - left
	if added > 0:
		_changed()
		if emit_global:
			Events.item_added.emit(id, added)
	return qty - added


## Remove itens (das pilhas mais vazias primeiro). Retorna true se removeu tudo.
func remove(id: String, qty: int = 1) -> bool:
	if count(id) < qty:
		return false
	var left := qty
	for i in range(slots.size() - 1, -1, -1):
		if left <= 0:
			break
		var s: Dictionary = slots[i]
		if s["id"] != id:
			continue
		var take: int = mini(int(s["qty"]), left)
		s["qty"] = int(s["qty"]) - take
		left -= take
		if int(s["qty"]) <= 0:
			slots.remove_at(i)
	_changed()
	if emit_global:
		Events.item_removed.emit(id, qty)
	return true


func remove_all(req: Dictionary) -> bool:
	if not has_all(req):
		return false
	for id in req:
		remove(id, int(req[id]))
	return true


func take_slot(index: int, qty: int = -1) -> Dictionary:
	if index < 0 or index >= slots.size():
		return {}
	var s: Dictionary = slots[index]
	var q: int = int(s["qty"]) if qty < 0 else mini(qty, int(s["qty"]))
	var out := {"id": s["id"], "qty": q, "dur": s.get("dur", -1.0)}
	s["qty"] = int(s["qty"]) - q
	if int(s["qty"]) <= 0:
		slots.remove_at(index)
	_changed()
	if emit_global:
		Events.item_removed.emit(out["id"], q)
	return out


## Transfere um slot para outro inventário. Retorna quantidade transferida.
func transfer_slot(index: int, other: Inventory, qty: int = -1) -> int:
	if index < 0 or index >= slots.size():
		return 0
	var s: Dictionary = slots[index]
	var q: int = int(s["qty"]) if qty < 0 else mini(qty, int(s["qty"]))
	var fit := other.can_fit(s["id"], q)
	if fit <= 0:
		return 0
	var taken := take_slot(index, fit)
	var left := other.add(taken["id"], int(taken["qty"]), float(taken["dur"]))
	if left > 0:
		add(taken["id"], left, float(taken["dur"]), true)
	return int(taken["qty"]) - left


func sort_by_category() -> void:
	slots.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ca := str(DB.item(a["id"]).get("category", ""))
		var cb := str(DB.item(b["id"]).get("category", ""))
		if ca == cb:
			return str(a["id"]) < str(b["id"])
		return ca < cb)
	_changed()


func damage_slot_durability(index: int, amount: float) -> bool:
	## Retorna true se o item quebrou.
	if index < 0 or index >= slots.size():
		return false
	var s: Dictionary = slots[index]
	if float(s.get("dur", -1.0)) < 0.0:
		return false
	s["dur"] = float(s["dur"]) - amount
	if float(s["dur"]) <= 0.0:
		slots.remove_at(index)
		_changed()
		return true
	_changed()
	return false


func value_total() -> int:
	var v := 0
	for s in slots:
		v += int(DB.item(s["id"]).get("value", 1)) * int(s["qty"])
	return v


func clear() -> void:
	slots.clear()
	_changed()


func _changed() -> void:
	changed.emit()
	if emit_global:
		Events.inventory_changed.emit()


func to_dict() -> Dictionary:
	return {"slots": slots.duplicate(true), "max_slots": max_slots, "max_weight": max_weight}


func from_dict(d: Dictionary) -> void:
	slots = []
	for s in d.get("slots", []):
		if DB.has_item(str(s.get("id", ""))):
			slots.append({"id": str(s["id"]), "qty": int(s.get("qty", 1)), "dur": float(s.get("dur", -1.0))})
	max_slots = int(d.get("max_slots", max_slots))
	max_weight = float(d.get("max_weight", max_weight))
	_changed()
