class_name CharAnims
extends RefCounted
## Animações CC0 da Universal Animation Library (Quaternius), adaptadas ao esqueleto do Caio por
## tools/godot/retarget_ual.gd. Troca Idle/Walk/Run e soma Sprint, Esquiva, Soco, Dano e Morte no
## AnimationPlayer de qualquer modelo com o esqueleto do Caio (Caio, inimigos humanos, lobby).

const PATH := "res://assets/animations/ual_anims.res"
static var _lib: AnimationLibrary


static func apply(model: Node) -> bool:
	if model == null:
		return false
	var ap := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap == null or model.find_children("*", "Skeleton3D", true, false).is_empty():
		return false
	if _lib == null:
		if not ResourceLoader.exists(PATH):
			return false
		_lib = load(PATH)
	var lib: AnimationLibrary = ap.get_animation_library("")
	if lib == null:
		return false
	for an: StringName in _lib.get_animation_list():
		if lib.has_animation(an):
			lib.remove_animation(an)
		lib.add_animation(an, _lib.get_animation(an))
	return true
