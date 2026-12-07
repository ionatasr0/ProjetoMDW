class_name DamageNumber
extends Label3D
## Número de dano que sobe e some (opcional nas configurações). Leve: um Label3D por acerto, 0,7 s.

static func spawn(parent: Node, at: Vector3, amount: float, strong: bool) -> void:
	if parent == null:
		return
	var l := DamageNumber.new()
	l.text = str(int(round(amount)))
	l.font_size = 64 if strong else 44
	l.pixel_size = 0.006
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.modulate = Color(1.0, 0.75, 0.25) if strong else Color(1, 1, 1)
	l.outline_size = 10
	l.outline_modulate = Color(0, 0, 0, 0.8)
	parent.add_child(l)
	l.global_position = at
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "global_position", at + Vector3(0, 0.8, 0), 0.7)
	tw.tween_property(l, "modulate:a", 0.0, 0.7).set_delay(0.25)
	tw.chain().tween_callback(l.queue_free)
