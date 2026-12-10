extends Node2D

const GRID_COLS := 12
const GRID_ROWS := 6
const CELL_SIZE := 84.0
const GRID_ORIGIN := Vector2(136.0, 92.0)

var wave_manager: WaveManager
var deck_controller: DeckAndBuildController
var touch_controller: MobileTouchController

var core_hp: int = 20
var game_speed: float = 1.0
var selected_card_index: int = -1

var path_cells: Array[Vector2i] = [
	Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1),
	Vector2i(3, 2), Vector2i(3, 3), Vector2i(3, 4),
	Vector2i(4, 4), Vector2i(5, 4), Vector2i(6, 4),
	Vector2i(6, 3), Vector2i(6, 2), Vector2i(6, 1),
	Vector2i(7, 1), Vector2i(8, 1), Vector2i(9, 1),
	Vector2i(9, 2), Vector2i(9, 3), Vector2i(10, 3), Vector2i(11, 3)
]

var path_points: PackedVector2Array = PackedVector2Array()
var enemies: Array[Dictionary] = []
var towers: Array[Dictionary] = []
var projectiles: Array[Dictionary] = []

var hero_pos: Vector2 = Vector2(520, 300)
var hero_target_pos: Vector2 = Vector2(520, 300)
var hero_attack_timer: float = 0.0

var drag_preview_pos: Vector2 = Vector2(-1000, -1000)
var is_dragging_card: bool = false

var lbl_hp: Label
var lbl_wave: Label
var lbl_ether: Label
var btn_wave: Button
var btn_speed: Button
var hand_container: HBoxContainer
var toast_label: Label

var tower_catalog := {
	"tower_fire_pyre": {"name": "Pira Ignea", "color": Color(0.95, 0.35, 0.2), "dmg": 28.0, "rate": 1.0, "range": 175.0, "element": "FIRE"},
	"tower_ice_crystal": {"name": "Cristal Glacial", "color": Color(0.25, 0.78, 0.98), "dmg": 14.0, "rate": 1.2, "range": 165.0, "element": "ICE"},
	"tower_earth_monolith": {"name": "Monolito", "color": Color(0.76, 0.58, 0.32), "dmg": 52.0, "rate": 0.65, "range": 155.0, "element": "EARTH"},
	"tower_wind_spiral": {"name": "Espiral Vento", "color": Color(0.45, 0.92, 0.65), "dmg": 16.0, "rate": 2.2, "range": 200.0, "element": "AIR"},
	"tower_poison_spore": {"name": "Esporo Veneno", "color": Color(0.65, 0.32, 0.88), "dmg": 20.0, "rate": 1.4, "range": 170.0, "element": "POISON"}
}

func _ready() -> void:
	_build_path_points()

	wave_manager = WaveManager.new()
	deck_controller = DeckAndBuildController.new()
	touch_controller = MobileTouchController.new()
	add_child(wave_manager)
	add_child(deck_controller)
	add_child(touch_controller)

	wave_manager.wave_started.connect(_on_wave_started)
	wave_manager.wave_completed.connect(_on_wave_completed)
	wave_manager.enemy_spawn_requested.connect(_on_enemy_spawn_requested)
	wave_manager.boss_spawned.connect(_on_boss_spawned)

	deck_controller.hand_updated.connect(_on_hand_updated)
	deck_controller.ether_changed.connect(_on_ether_changed)
	deck_controller.tower_summoned.connect(_on_tower_summoned)
	deck_controller.tower_upgraded.connect(_on_tower_upgraded)
	deck_controller.spell_cast.connect(_on_spell_cast)

	touch_controller.card_drag_moved.connect(_on_card_drag_moved)
	touch_controller.card_drag_released.connect(_on_card_drag_released)
	touch_controller.arena_tapped.connect(_on_arena_tapped)

	_build_mobile_ui()
	_init_game_data()

func _build_path_points() -> void:
	path_points.clear()
	for cell in path_cells:
		path_points.append(GRID_ORIGIN + Vector2(cell.x + 0.5, cell.y + 0.5) * CELL_SIZE)

func _init_game_data() -> void:
	var stage_cfg := {
		"total_waves": 50,
		"boss_milestones": {
			"25": {"boss_id": "boss_forest_golem", "hp_scale": 3.5},
			"50": {"boss_id": "boss_ancient_treant", "hp_scale": 6.0}
		},
		"wave_templates": [
			{"wave_range": [1, 50], "enemy_pool": ["goblin_scout", "armored_beetle", "forest_wisp"], "base_count": 7, "count_growth_per_wave": 2, "spawn_interval": 0.75}
		]
	}
	wave_manager.initialize_stage(stage_cfg)

	var starter_deck: Array[Dictionary] = [
		{"id": "c1", "name": "Pira Ignea", "type": "SUMMON_TOWER", "tower_id": "tower_fire_pyre", "ether_cost": 2, "color": Color(0.95, 0.35, 0.2)},
		{"id": "c2", "name": "Pira Ignea", "type": "SUMMON_TOWER", "tower_id": "tower_fire_pyre", "ether_cost": 2, "color": Color(0.95, 0.35, 0.2)},
		{"id": "c3", "name": "Cristal Gelo", "type": "SUMMON_TOWER", "tower_id": "tower_ice_crystal", "ether_cost": 2, "color": Color(0.25, 0.78, 0.98)},
		{"id": "c4", "name": "Monolito", "type": "SUMMON_TOWER", "tower_id": "tower_earth_monolith", "ether_cost": 3, "color": Color(0.76, 0.58, 0.32)},
		{"id": "c5", "name": "Espiral Vento", "type": "SUMMON_TOWER", "tower_id": "tower_wind_spiral", "ether_cost": 2, "color": Color(0.45, 0.92, 0.65)},
		{"id": "c6", "name": "Esporo Veneno", "type": "SUMMON_TOWER", "tower_id": "tower_poison_spore", "ether_cost": 2, "color": Color(0.65, 0.32, 0.88)},
		{"id": "c7", "name": "Meteoro (Feitico)", "type": "SPELL", "ether_cost": 3, "damage": 120.0, "radius": 140.0, "color": Color(1.0, 0.55, 0.1)}
	]
	deck_controller.setup_starting_deck(starter_deck)
	_on_ether_changed(deck_controller.current_ether, deck_controller.MAX_ETHER)

func _build_mobile_ui() -> void:
	var ui_layer := CanvasLayer.new()
	add_child(ui_layer)

	var top_bar := Panel.new()
	top_bar.position = Vector2(0, 0)
	top_bar.size = Vector2(1280, 68)
	ui_layer.add_child(top_bar)

	lbl_hp = Label.new()
	lbl_hp.position = Vector2(24, 18)
	lbl_hp.add_theme_font_size_override("font_size", 24)
	lbl_hp.text = "Nucleo: 20"
	top_bar.add_child(lbl_hp)

	lbl_wave = Label.new()
	lbl_wave.position = Vector2(220, 18)
	lbl_wave.add_theme_font_size_override("font_size", 24)
	lbl_wave.text = "Onda: 0 / 50 (Chefes: 25 & 50)"
	top_bar.add_child(lbl_wave)

	lbl_ether = Label.new()
	lbl_ether.position = Vector2(620, 18)
	lbl_ether.add_theme_font_size_override("font_size", 24)
	lbl_ether.text = "Eter: 6.0 / 10"
	top_bar.add_child(lbl_ether)

	btn_speed = Button.new()
	btn_speed.position = Vector2(880, 10)
	btn_speed.size = Vector2(110, 48)
	btn_speed.text = "Vel: 1x"
	btn_speed.pressed.connect(_toggle_speed)
	top_bar.add_child(btn_speed)

	btn_wave = Button.new()
	btn_wave.position = Vector2(1010, 10)
	btn_wave.size = Vector2(245, 48)
	btn_wave.text = "INICIAR ONDA"
	btn_wave.pressed.connect(func(): wave_manager.start_next_wave())
	top_bar.add_child(btn_wave)

	hand_container = HBoxContainer.new()
	hand_container.position = Vector2(240, 565)
	hand_container.size = Vector2(800, 140)
	hand_container.alignment = BoxContainer.ALIGNMENT_CENTER
	hand_container.add_theme_constant_override("separation", 16)
	ui_layer.add_child(hand_container)

	toast_label = Label.new()
	toast_label.position = Vector2(340, 74)
	toast_label.size = Vector2(600, 32)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.add_theme_font_size_override("font_size", 20)
	toast_label.text = "Arraste uma carta para o tabuleiro ou toque no mapa para mover Ignis"
	ui_layer.add_child(toast_label)

func _on_hand_updated(hand: Array[Dictionary]) -> void:
	for child in hand_container.get_children():
		child.queue_free()

	for i in range(hand.size()):
		var card := hand[i]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(145, 132)
		btn.text = "%s
[%d Eter]" % [card.get("name", "Carta"), int(card.get("ether_cost", 1))]
		btn.modulate = card.get("color", Color.WHITE)
		var idx := i
		btn.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventScreenTouch and ev.pressed:
				is_dragging_card = true
				selected_card_index = idx
				touch_controller.start_card_drag(idx, ev.index)
		)
		hand_container.add_child(btn)

func _on_card_drag_moved(_hand_index: int, target_world_pos: Vector2) -> void:
	drag_preview_pos = target_world_pos
	queue_redraw()

func _on_card_drag_released(hand_index: int, target_world_pos: Vector2) -> void:
	is_dragging_card = false
	drag_preview_pos = Vector2(-1000, -1000)
	var grid_pos := _world_to_grid(target_world_pos)
	var valid := _is_valid_build_cell(grid_pos)
	deck_controller.try_play_card(hand_index, grid_pos, target_world_pos, valid)
	queue_redraw()

func _on_arena_tapped(world_pos: Vector2) -> void:
	hero_target_pos = world_pos
	toast_label.text = "Heroi Ignis movendo-se para posicao tatica!"

func _world_to_grid(pos: Vector2) -> Vector2i:
	var local := pos - GRID_ORIGIN
	return Vector2i(int(floor(local.x / CELL_SIZE)), int(floor(local.y / CELL_SIZE)))

func _is_valid_build_cell(cell: Vector2i) -> bool:
	if cell.x < 0 or cell.x >= GRID_COLS or cell.y < 0 or cell.y >= GRID_ROWS:
		return false
	if path_cells.has(cell):
		return false
	return true

func _on_tower_summoned(tower_id: String, grid_pos: Vector2i) -> void:
	var center := GRID_ORIGIN + Vector2(grid_pos.x + 0.5, grid_pos.y + 0.5) * CELL_SIZE
	towers.append({
		"tower_id": tower_id,
		"grid_pos": grid_pos,
		"pos": center,
		"level": 1,
		"cooldown": 0.0
	})
	toast_label.text = "Torre invocada: %s (Nv.1)" % tower_catalog[tower_id]["name"]

func _on_tower_upgraded(grid_pos: Vector2i, new_level: int) -> void:
	for t in towers:
		if t["grid_pos"] == grid_pos:
			t["level"] = new_level
			toast_label.text = "FUSAO! Torre evoluida para Nivel %d!" % new_level
			break

func _on_spell_cast(card_data: Dictionary, world_pos: Vector2) -> void:
	var radius: float = float(card_data.get("radius", 130.0))
	var dmg: float = float(card_data.get("damage", 100.0))
	for e in enemies:
		if e["pos"].distance_to(world_pos) <= radius:
			e["hp"] -= dmg
	toast_label.text = "Feitico %s conjurado!" % card_data.get("name", "")

func _on_wave_started(wave_num: int, total: int, is_boss: bool) -> void:
	deck_controller.on_wave_started()
	btn_wave.disabled = true
	lbl_wave.text = "Onda: %d / %d %s" % [wave_num, total, "[CHEFE!]" if is_boss else ""]

func _on_wave_completed(wave_num: int, is_clear: bool) -> void:
	deck_controller.on_wave_ended()
	btn_wave.disabled = false
	if is_clear:
		toast_label.text = "VITORIA! Todas as %d ondas concluidas!" % wave_num
	else:
		toast_label.text = "Onda %d limpa! Prepare suas torres." % wave_num

func _on_boss_spawned(boss_data: Dictionary, milestone_type: String) -> void:
	toast_label.text = "ALERTA DE %s: %s entrou na arena!" % [milestone_type, boss_data.get("boss_id", "Chefe")]

func _on_enemy_spawn_requested(enemy_id: String, hp_mult: float) -> void:
	var is_boss := enemy_id.begins_with("boss_")
	var base_hp := 260.0 if is_boss else 45.0
	var speed := 42.0 if is_boss else (95.0 if enemy_id == "goblin_scout" else 68.0)
	enemies.append({
		"id": enemy_id,
		"is_boss": is_boss,
		"pos": path_points[0],
		"wp_index": 1,
		"hp": base_hp * hp_mult,
		"max_hp": base_hp * hp_mult,
		"speed": speed,
		"slow_timer": 0.0
	})

func _on_ether_changed(cur: float, max_e: float) -> void:
	lbl_ether.text = "Eter: %.1f / %d" % [cur, int(max_e)]

func _toggle_speed() -> void:
	game_speed = 2.0 if game_speed == 1.0 else 1.0
	Engine.time_scale = game_speed
	btn_speed.text = "Vel: %dx" % int(game_speed)

func _process(delta: float) -> void:
	_update_hero(delta)
	_update_towers(delta)
	_update_projectiles(delta)
	_update_enemies(delta)
	queue_redraw()

func _update_hero(delta: float) -> void:
	hero_pos = hero_pos.move_toward(hero_target_pos, 220.0 * delta)
	hero_attack_timer -= delta
	if hero_attack_timer <= 0.0 and not enemies.is_empty():
		var target := _find_closest_enemy(hero_pos, 190.0)
		if not target.is_empty():
			hero_attack_timer = 0.85
			projectiles.append({"pos": hero_pos, "target": target, "dmg": 26.0, "color": Color.ORANGE_RED, "element": "FIRE"})

func _update_towers(delta: float) -> void:
	for t in towers:
		t["cooldown"] -= delta
		if t["cooldown"] <= 0.0:
			var stats: Dictionary = tower_catalog[t["tower_id"]]
			var lvl: int = int(t["level"])
			var target := _find_closest_enemy(t["pos"], float(stats["range"]))
			if not target.is_empty():
				t["cooldown"] = 1.0 / (float(stats["rate"]) * (1.0 + 0.25 * (lvl - 1)))
				projectiles.append({
					"pos": t["pos"],
					"target": target,
					"dmg": float(stats["dmg"]) * (1.0 + 0.55 * (lvl - 1)),
					"color": stats["color"],
					"element": stats["element"]
				})

func _update_projectiles(delta: float) -> void:
	for i in range(projectiles.size() - 1, -1, -1):
		var p := projectiles[i]
		var target: Dictionary = p["target"]
		if not enemies.has(target):
			projectiles.remove_at(i)
			continue
		p["pos"] = p["pos"].move_toward(target["pos"], 480.0 * delta)
		if p["pos"].distance_to(target["pos"]) < 14.0:
			target["hp"] -= float(p["dmg"])
			if p["element"] == "ICE":
				target["slow_timer"] = 2.0
			projectiles.remove_at(i)

func _update_enemies(delta: float) -> void:
	for i in range(enemies.size() - 1, -1, -1):
		var e := enemies[i]
		if e["hp"] <= 0.0:
			enemies.remove_at(i)
			wave_manager.on_enemy_removed()
			continue

		if e["slow_timer"] > 0.0:
			e["slow_timer"] -= delta
		var spd: float = float(e["speed"]) * (0.55 if e["slow_timer"] > 0.0 else 1.0)

		var wp_idx: int = int(e["wp_index"])
		if wp_idx < path_points.size():
			var dest: Vector2 = path_points[wp_idx]
			e["pos"] = e["pos"].move_toward(dest, spd * delta)
			if e["pos"].distance_to(dest) < 4.0:
				e["wp_index"] = wp_idx + 1
		else:
			core_hp = max(0, core_hp - (5 if e["is_boss"] else 1))
			lbl_hp.text = "Nucleo: %d" % core_hp
			enemies.remove_at(i)
			wave_manager.on_enemy_removed()

func _find_closest_enemy(origin: Vector2, max_range: float) -> Dictionary:
	var best: Dictionary = {}
	var best_dist := max_range
	for e in enemies:
		var d := origin.distance_to(e["pos"])
		if d <= best_dist:
			best_dist = d
			best = e
	return best

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(1280, 720)), Color(0.11, 0.13, 0.16))

	for x in range(GRID_COLS):
		for y in range(GRID_ROWS):
			var cell := Vector2i(x, y)
			var rect := Rect2(GRID_ORIGIN + Vector2(x, y) * CELL_SIZE, Vector2(CELL_SIZE - 4, CELL_SIZE - 4))
			var col := Color(0.24, 0.21, 0.18) if path_cells.has(cell) else Color(0.16, 0.22, 0.19)
			draw_rect(rect, col)

	if path_points.size() > 1:
		draw_polyline(path_points, Color(0.65, 0.52, 0.35, 0.6), 14.0)

	if is_dragging_card:
		var hover_cell := _world_to_grid(drag_preview_pos)
		if hover_cell.x >= 0 and hover_cell.x < GRID_COLS and hover_cell.y >= 0 and hover_cell.y < GRID_ROWS:
			var h_rect := Rect2(GRID_ORIGIN + Vector2(hover_cell.x, hover_cell.y) * CELL_SIZE, Vector2(CELL_SIZE - 4, CELL_SIZE - 4))
			var h_col := Color(0.2, 0.9, 0.3, 0.45) if _is_valid_build_cell(hover_cell) else Color(0.9, 0.2, 0.2, 0.45)
			draw_rect(h_rect, h_col)

	for t in towers:
		var col: Color = tower_catalog[t["tower_id"]]["color"]
		draw_circle(t["pos"], 26.0 + (int(t["level"]) * 3.0), col)
		draw_arc(t["pos"], float(tower_catalog[t["tower_id"]]["range"]), 0, TAU, 32, Color(col.r, col.g, col.b, 0.15), 1.5)

	draw_circle(hero_pos, 20.0, Color(1.0, 0.85, 0.2))
	draw_arc(hero_pos, 24.0, 0, TAU, 24, Color.WHITE, 2.0)

	for e in enemies:
		var radius := 24.0 if e["is_boss"] else 14.0
		var ecol := Color(0.85, 0.15, 0.35) if e["is_boss"] else Color(0.9, 0.3, 0.3)
		draw_circle(e["pos"], radius, ecol)
		var hp_ratio := clampf(float(e["hp"]) / float(e["max_hp"]), 0.0, 1.0)
		draw_rect(Rect2(e["pos"] + Vector2(-20, -radius - 10), Vector2(40 * hp_ratio, 5)), Color.GREEN)

	for p in projectiles:
		draw_circle(p["pos"], 6.0, p["color"])
