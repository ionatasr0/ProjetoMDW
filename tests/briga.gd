extends Node
## Briga de verdade (sem invencibilidade nem atalho): todos os golpes, todos os inimigos, com o Caio podendo morrer.
## Rodar também no motor RELEASE: lá um erro de script que aqui só avisa pode fechar o jogo.
## godot --headless --path . res://tests/briga.tscn -- --tempo=90

var t := 0.0
var limit := 90.0
var scene: Node
var combat: PlayerCombat
var player: PlayerController
var act := 0.0
var sp := 0.0
var acts := {}
var rng := RandomNumberGenerator.new()
var deaths := 0
var kills := 0
var inside := false
var forced := false


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--tempo="):
			limit = float(a.substr(8))
		if a.begins_with("--semente="):
			rng.seed = int(a.substr(10))
	Game.new_game("sobrevivente")
	Game.set_flag("abertura_pendente")
	Game.set_flag("abertura_vista")
	scene = (load("res://scenes/test/cena_teste.tscn") as PackedScene).instantiate()
	add_child(scene)
	combat = scene.get_node("Combate")
	player = scene.get_node("Jogador")
	Events.enemy_killed.connect(func(_k: String) -> void: kills += 1)
	Events.player_died.connect(func() -> void:
		deaths += 1
		_check_bag.call_deferred())
	for it: String in ITEMS:
		Game.inventory.add(it, 1)


const ITEMS: Array[String] = ["pe_de_cabra", "vela_ignicao", "chave_inglesa", "tecido", "sucata"]
var bad := 0


## Depois de morrer: mochila inteira e peças da missão no lugar.
func _check_bag() -> void:
	for s: Dictionary in Game.inventory.slots:
		if str(s.get("id", "")) == "":
			bad += 1
	for it: String in ["pe_de_cabra", "vela_ignicao", "chave_inglesa"]:
		if not Game.inventory.has(it):
			bad += 1
	if Game.inventory.add("sucata", 1) != 0:
		bad += 1


func _process(d: float) -> void:
	t += d
	if not forced and t > limit * 0.3:      # garante pelo menos uma morte por rodada
		forced = true
		combat.invulnerable_t = 0.0
		combat.blocking = false
		combat.on_hit(9999.0, null)
	act -= d
	sp -= d
	if t > limit:
		print(("BRIGA OK" if bad == 0 and deaths > 0 else "BRIGA FALHOU (%d)" % bad) + ": %d mortes de inimigo, %d do Caio, golpes %s" % [kills, deaths, acts])
		get_tree().quit()
		return
	if t > limit * 0.5 and not inside:
		inside = true
		(scene.get_node("Missao") as MissaoMercado).teleport(MissaoMercado.SETTLE_POS + Vector3(0, 0.1, 0))
	if sp <= 0.0:
		sp = 4.0
		if get_tree().get_nodes_in_group(Enemy.GROUP).size() < 14:
			var tp: String = ["silente", "corredor", "saqueador", "brutamontes", "drone"][rng.randi() % (4 if inside else 5)]
			var e := Enemy.create(tp, player.global_position + Vector3(rng.randf_range(-3, 3), 0.1, rng.randf_range(-3, 3)))
			e.target = player
			scene.add_child(e)
	if act <= 0.0:
		act = rng.randf_range(0.05, 0.4)
		Game.survival.stamina = 100.0
		var k: String = ["leve", "leve", "leve", "pesado", "chute", "esquiva", "defesa", "furia", "curar"][rng.randi() % 9]
		acts[k] = int(acts.get(k, 0)) + 1
		combat.set_block(k == "defesa")
		match k:
			"leve": combat.attack()
			"pesado": combat.attack(true)
			"chute": combat.kick()
			"esquiva": combat.dodge()
			"furia":
				combat.fury = 100.0
				combat.activate_fury()
			"curar": (scene.get_node("UI/HUD") as GameHUD).quick_heal()
