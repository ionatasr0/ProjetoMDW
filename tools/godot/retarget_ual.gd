extends SceneTree
## Adapta animações da Universal Animation Library (Quaternius, CC0) para o esqueleto do Caio e grava em
## assets/animations/ual_anims.res; CharAnims.apply() troca/soma as animações no Caio, nos inimigos e no lobby.
## A biblioteca NÃO fica no repositório (tamanho). Baixar e rodar:
##   git clone --depth 1 https://github.com/J-Ponzo/gltf-universal-animation-library.git /tmp/ual/repo
##   godot --headless --path . -s res://tools/godot/retarget_ual.gd -- --src=/tmp/ual/repo/glTF/AnimationLibrary_Godot_Standard.gltf
## Método: para cada osso mapeado, rotação no espaço do esqueleto = delta da fonte (pose × descanso⁻¹)
## aplicado ao descanso do alvo já alinhado à direção do osso da fonte (corrige T-pose × A-pose).

const BASE := "res://tools/godot/base/caio_base.glb"
const OUT := "res://assets/animations/ual_anims.res"   ## aplicado em jogo por CharAnims.apply (nomes de osso do GLB importado)
const MAP := {
	"hips": "DEF-hips", "spine": "DEF-spine.001", "chest": "DEF-spine.003", "neck": "DEF-neck", "head": "DEF-head",
	"upper_arm.L": "DEF-upper_arm.L", "forearm.L": "DEF-forearm.L", "upper_arm.R": "DEF-upper_arm.R", "forearm.R": "DEF-forearm.R",
	"thigh.L": "DEF-thigh.L", "shin.L": "DEF-shin.L", "foot.L": "DEF-foot.L",
	"thigh.R": "DEF-thigh.R", "shin.R": "DEF-shin.R", "foot.R": "DEF-foot.R",
}
## nome no jogo <- animação da biblioteca (Run/Walk/Idle substituem as antigas; as outras ficam para o combate)
const ANIMS := {"Run": "Jog_Fwd_Loop", "Sprint": "Sprint_Loop", "Walk": "Walk_Loop", "Idle": "Idle_Loop",
	"Esquiva": "Roll", "Soco": "Punch_Jab", "Dano": "Hit_Chest", "Morte": "Death01"}
const FPS := 30.0


func _init() -> void:
	var src_path := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--src="):
			src_path = a.substr(6)
	if src_path == "" or not FileAccess.file_exists(src_path):
		print("faltou --src=<AnimationLibrary_Godot_Standard.gltf>")
		quit(1)
		return
	var sdoc := GLTFDocument.new()
	var sst := GLTFState.new()
	if sdoc.append_from_file(src_path, sst) != OK:
		quit(1)
		return
	var src: Node = sdoc.generate_scene(sst)
	root.add_child(src)
	var ssk: Skeleton3D = src.find_children("*", "Skeleton3D", true, false)[0]
	var sap: AnimationPlayer = src.find_children("*", "AnimationPlayer", true, false)[0]
	var tgt: Node = (load(BASE) as PackedScene).instantiate()
	root.add_child(tgt)
	var tsk: Skeleton3D = tgt.find_children("*", "Skeleton3D", true, false)[0]
	var tap: AnimationPlayer = tgt.find_children("*", "AnimationPlayer", true, false)[0]
	var skel_path := String(tap.get_node(tap.root_node).get_path_to(tsk))
	var lib := AnimationLibrary.new()
	# alinhamento de descanso por osso: leva a direção do osso-alvo para a direção do osso-fonte
	var align := {}
	for tb: String in MAP:
		var ti := tsk.find_bone(tb)
		var si := ssk.find_bone(MAP[tb])
		var td := tsk.get_bone_global_rest(ti).basis.y.normalized()
		var sd := ssk.get_bone_global_rest(si).basis.y.normalized()
		align[tb] = Quaternion(td, sd) if td.dot(sd) < 0.9999 else Quaternion.IDENTITY
	var s_hip := ssk.get_bone_global_rest(ssk.find_bone("DEF-hips")).origin
	var t_hip := tsk.get_bone_global_rest(tsk.find_bone("hips")).origin
	var hscale := t_hip.y / maxf(s_hip.y, 0.01)
	var lib_names := sap.get_animation_list()
	for game_name: String in ANIMS:
		var sname: String = ANIMS[game_name]
		var full := sname if lib_names.has(sname) else ""
		if full == "":
			for n in lib_names:
				if String(n).ends_with("/" + sname):
					full = n
		if full == "":
			print("  (não achei ", sname, ")")
			continue
		var sa := sap.get_animation(full)
		var anim := Animation.new()
		anim.length = sa.length
		anim.loop_mode = Animation.LOOP_LINEAR if sname.ends_with("_Loop") else Animation.LOOP_NONE
		var rot_tracks := {}
		for tb: String in MAP:
			var k := anim.add_track(Animation.TYPE_ROTATION_3D)
			anim.track_set_path(k, NodePath(skel_path + ":" + tb.replace(".", "_")))
			rot_tracks[tb] = k
		var pos_track := anim.add_track(Animation.TYPE_POSITION_3D)
		anim.track_set_path(pos_track, NodePath(skel_path + ":hips"))
		sap.play(full)
		var frames := int(ceil(sa.length * FPS))
		for f in frames + 1:
			var t := minf(f / FPS, sa.length)
			sap.seek(t, true)
			# globais do alvo, osso por osso (pais antes dos filhos — a ordem do esqueleto já é essa)
			var tg := {}
			for ti in tsk.get_bone_count():
				var tb := tsk.get_bone_name(ti)
				var tp := tsk.get_bone_parent(ti)
				var parent_g := Transform3D() if tp < 0 else (tg[tsk.get_bone_name(tp)] as Transform3D)
				var rest_g := tsk.get_bone_global_rest(ti)
				var g := parent_g * tsk.get_bone_rest(ti)
				if MAP.has(tb):
					var si := ssk.find_bone(MAP[tb])
					var sg := ssk.get_bone_global_pose(si).basis.get_rotation_quaternion()
					var sr := ssk.get_bone_global_rest(si).basis.get_rotation_quaternion()
					var delta := sg * sr.inverse()
					var q := delta * (align[tb] as Quaternion) * rest_g.basis.get_rotation_quaternion()
					g = Transform3D(Basis(q), g.origin)
				tg[tb] = g
				if MAP.has(tb):
					var local_q := (parent_g.basis.get_rotation_quaternion().inverse() * g.basis.get_rotation_quaternion()).normalized()
					anim.rotation_track_insert_key(rot_tracks[tb], t, local_q)
			var sh := ssk.get_bone_global_pose(ssk.find_bone("DEF-hips")).origin - s_hip
			anim.position_track_insert_key(pos_track, t, tsk.get_bone_rest(tsk.find_bone("hips")).origin + Vector3(0, sh.y * hscale, 0))
		if lib.has_animation(game_name):
			lib.remove_animation(game_name)
		lib.add_animation(game_name, anim)
		print("  ", game_name, " <- ", full, " (", frames, " quadros)")
	src.free()
	var err := ResourceSaver.save(lib, OUT)
	print("ual_anims.res: ", error_string(err), " — ", lib.get_animation_list())
	quit(0 if err == OK else 1)
