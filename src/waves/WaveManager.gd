class_name WaveManager
extends Node

signal wave_started(wave_number: int, total_waves: int, is_boss_wave: bool)
signal wave_completed(wave_number: int, is_stage_clear: bool)
signal boss_spawned(boss_data: Dictionary, milestone_type: String)
signal enemy_spawn_requested(enemy_id: String, hp_multiplier: float)

@export var total_waves: int = 50
@export var base_wave_ether_reward: int = 4

var current_wave: int = 0
var active_enemies: int = 0
var is_spawning: bool = false
var stage_config: Dictionary = {}

var mid_boss_wave: int:
	get: return int(total_waves / 2.0)

var final_boss_wave: int:
	get: return total_waves

func initialize_stage(config: Dictionary) -> void:
	stage_config = config
	total_waves = int(config.get("total_waves", 50))
	current_wave = 0
	active_enemies = 0

func start_next_wave() -> void:
	if is_spawning or active_enemies > 0:
		return
	if current_wave >= total_waves:
		return

	current_wave += 1
	var is_mid_boss := (current_wave == mid_boss_wave)
	var is_final_boss := (current_wave == final_boss_wave)
	var is_boss_wave := is_mid_boss or is_final_boss

	emit_signal("wave_started", current_wave, total_waves, is_boss_wave)
	_run_wave_spawner(current_wave, is_mid_boss, is_final_boss)

func _run_wave_spawner(wave_num: int, is_mid_boss: bool, is_final_boss: bool) -> void:
	is_spawning = true
	var difficulty_factor := 1.0 + (pow(wave_num, 1.35) * (0.14 if total_waves == 30 else 0.08))
	var template := _get_template_for_wave(wave_num)

	var enemy_count: int = int(template.get("base_count", 8)) + (wave_num * int(template.get("count_growth_per_wave", 2)))
	var spawn_interval: float = float(template.get("spawn_interval", 0.75))
	var pool: Array = template.get("enemy_pool", ["goblin_scout"])

	for i in range(enemy_count):
		var chosen_enemy: String = str(pool[i % pool.size()])
		_spawn_unit(chosen_enemy, difficulty_factor)
		await get_tree().create_timer(spawn_interval).timeout

	if is_mid_boss or is_final_boss:
		var milestone_key := str(wave_num)
		var bosses: Dictionary = stage_config.get("boss_milestones", {})
		if bosses.has(milestone_key):
			var boss_cfg: Dictionary = bosses[milestone_key]
			var boss_hp_mult: float = difficulty_factor * float(boss_cfg.get("hp_scale", 2.0))
			_spawn_unit(str(boss_cfg["boss_id"]), boss_hp_mult)
			emit_signal("boss_spawned", boss_cfg, "FINAL_BOSS" if is_final_boss else "MID_BOSS")

	is_spawning = false
	_check_wave_clear()

func _spawn_unit(unit_id: String, hp_mult: float) -> void:
	active_enemies += 1
	emit_signal("enemy_spawn_requested", unit_id, hp_mult)

func on_enemy_removed() -> void:
	active_enemies = max(0, active_enemies - 1)
	_check_wave_clear()

func _check_wave_clear() -> void:
	if not is_spawning and active_enemies == 0:
		var is_stage_clear := (current_wave >= total_waves)
		emit_signal("wave_completed", current_wave, is_stage_clear)

func _get_template_for_wave(wave_num: int) -> Dictionary:
	var templates: Array = stage_config.get("wave_templates", [])
	for t in templates:
		var r: Array = t.get("wave_range", [1, 50])
		if wave_num >= int(r[0]) and wave_num <= int(r[1]):
			return t
	return {}
