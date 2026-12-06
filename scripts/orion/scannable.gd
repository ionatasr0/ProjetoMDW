class_name Scannable
extends Node3D
## Algo no mundo que o Orion pode analisar. O conteúdo vem dos dados:
## kind "item" (items.json), "machine" (machines.json) ou "target" (scan_targets.json).
## Fica no grupo "scannable"; some da busca quando o nó estiver invisível (ex.: caixa já coletada).

const GROUP := "scannable"

@export var kind: String = "target"
@export var target_id: String = ""
@export var needs_control: bool = false  ## só alcançável com o Orion em controle direto


static func make(p_kind: String, p_id: String, pos: Vector3) -> Scannable:
	var s := Scannable.new()
	s.kind = p_kind
	s.target_id = p_id
	s.name = "Scan_" + p_id
	s.position = pos
	if p_kind == "target":
		s.needs_control = bool(DB.scan_targets.get(p_id, {}).get("needs_control", false))
	return s


func _ready() -> void:
	add_to_group(GROUP)


func display_name() -> String:
	return str(OrionBrain.info(kind, target_id).get("name", target_id))


func is_analyzed() -> bool:
	return Game.knowledge.is_discovered(kind, target_id)
