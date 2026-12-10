class_name DeckAndBuildController
extends Node

signal hand_updated(hand: Array[Dictionary])
signal ether_changed(current_ether: float, max_ether: float)
signal tower_summoned(tower_id: String, grid_pos: Vector2i)
signal tower_upgraded(grid_pos: Vector2i, new_level: int)
signal spell_cast(card_data: Dictionary, world_pos: Vector2)

const MAX_HAND_SIZE: int = 5
const MAX_ETHER: float = 10.0

var current_ether: float = 6.0
var ether_regen_per_sec: float = 1.2
var in_combat: bool = false

var draw_pile: Array[Dictionary] = []
var hand: Array[Dictionary] = []
var discard_pile: Array[Dictionary] = []
var placed_towers: Dictionary = {}

func _process(delta: float) -> void:
	if in_combat and current_ether < MAX_ETHER:
		modify_ether(ether_regen_per_sec * delta)

func setup_starting_deck(deck_list: Array[Dictionary]) -> void:
	draw_pile = deck_list.duplicate(true)
	draw_pile.shuffle()
	hand.clear()
	discard_pile.clear()
	draw_up_to_hand_limit()

func on_wave_started() -> void:
	in_combat = true
	modify_ether(4.0)
	draw_up_to_hand_limit()

func on_wave_ended() -> void:
	in_combat = false

func draw_up_to_hand_limit() -> void:
	while hand.size() < MAX_HAND_SIZE:
		if not _draw_single_card():
			break
	emit_signal("hand_updated", hand)

func _draw_single_card() -> bool:
	if draw_pile.is_empty():
		if discard_pile.is_empty():
			return false
		draw_pile = discard_pile.duplicate(true)
		discard_pile.clear()
		draw_pile.shuffle()

	hand.append(draw_pile.pop_back())
	return true

func try_play_card(hand_index: int, grid_pos: Vector2i, world_pos: Vector2, is_valid_build_cell: bool) -> bool:
	if hand_index < 0 or hand_index >= hand.size():
		return false

	var card: Dictionary = hand[hand_index]
	var cost: float = float(card.get("ether_cost", 1))

	if current_ether < cost:
		return false

	var card_type: String = str(card.get("type", ""))
	var success := false

	match card_type:
		"SUMMON_TOWER":
			success = _handle_tower_card(card, grid_pos, is_valid_build_cell)
		"SPELL":
			emit_signal("spell_cast", card, world_pos)
			success = true
		"TERRAIN":
			success = true

	if success:
		modify_ether(-cost)
		var played_card: Dictionary = hand[hand_index]
		hand.remove_at(hand_index)
		discard_pile.append(played_card)
		emit_signal("hand_updated", hand)

	return success

func _handle_tower_card(card: Dictionary, grid_pos: Vector2i, is_valid_build_cell: bool) -> bool:
	var incoming_tower_id: String = str(card.get("tower_id", ""))

	if placed_towers.has(grid_pos):
		var existing: Dictionary = placed_towers[grid_pos]
		if existing["tower_id"] == incoming_tower_id and int(existing["level"]) < 3:
			existing["level"] = int(existing["level"]) + 1
			emit_signal("tower_upgraded", grid_pos, int(existing["level"]))
			return true
		return false

	if is_valid_build_cell:
		placed_towers[grid_pos] = {
			"tower_id": incoming_tower_id,
			"level": 1
		}
		emit_signal("tower_summoned", incoming_tower_id, grid_pos)
		return true

	return false

func modify_ether(amount: float) -> void:
	current_ether = clampf(current_ether + amount, 0.0, MAX_ETHER)
	emit_signal("ether_changed", current_ether, MAX_ETHER)

func add_drafted_card_to_deck(new_card: Dictionary) -> void:
	discard_pile.append(new_card.duplicate(true))
