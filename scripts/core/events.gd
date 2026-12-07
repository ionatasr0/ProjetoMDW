extends Node
## Barramento global de eventos do MDW.
## Sistemas se comunicam por sinais aqui, evitando dependências diretas.

# Inventário / itens
signal item_added(item_id: String, qty: int)
signal item_removed(item_id: String, qty: int)
signal inventory_changed
signal equipment_changed
signal item_crafted(item_id: String, qty: int)
signal item_used(item_id: String)
signal item_dismantled(item_id: String)

# Conhecimento e descobertas
signal knowledge_learned(node_id: String)
signal research_started(research_id: String)
signal research_done(research_id: String)
signal blueprint_unlocked(blueprint_id: String)
signal salvaged(spot_kind: String)
signal knowledge_fragments_changed(area: String, amount: int)
signal discovery_registered(kind: String, id: String)
signal document_read(doc_id: String)
signal scanned(kind: String, id: String)
signal puzzle_solved(puzzle_id: String)

# Mundo
signal machine_repaired(machine_id: String)
signal structure_built(structure_id: String)
signal poi_reached(poi_id: String)
signal region_changed(region_id: String)
signal flag_set(flag: String, value: Variant)
signal world_state_changed

# Combate
signal enemy_killed(enemy_type: String)
signal noise(position: Vector3, radius: float)
signal enemy_damaged(enemy_type: String, amount: float)
signal player_attacked(weapon_id: String)
signal player_damaged(amount: float)
signal player_died
signal player_respawned

# NPCs
signal npc_talked(npc_id: String)
signal npc_recruited(npc_id: String)
signal reputation_changed(community: String, value: int)

# Veículos
signal vehicle_entered(vehicle_id: String)
signal vehicle_exited(vehicle_id: String)

# Sobrevivência / tempo
signal rested(hours: float)
signal time_tick(hour: float, day: int)
signal day_passed(day: int)
signal weather_changed(weather: String)
signal survival_changed

# Missões / campanha
signal quest_started(quest_id: String)
signal quest_updated(quest_id: String)
signal quest_completed(quest_id: String)
signal chapter_started(chapter: int)
signal campaign_finished(ending_id: String)

# Assentamentos / grupo
signal settlement_changed
signal party_changed
signal character_level_up(char_id: String, level: int)

# Orion
signal orion_say(text: String, mood: String)
signal orion_mood(mood: String)
signal orion_control_changed(active: bool)

# Interface / sistema
signal notify(text: String, kind: String)
signal request_ui(screen: String, arg: Variant)
signal settings_changed
signal before_save
signal game_saved(slot: String)
signal game_loaded(slot: String)


func toast(text: String, kind: String = "info") -> void:
	notify.emit(text, kind)
