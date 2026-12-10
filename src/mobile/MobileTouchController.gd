class_name MobileTouchController
extends Node

signal card_drag_moved(hand_index: int, target_world_pos: Vector2)
signal card_drag_released(hand_index: int, target_world_pos: Vector2)
signal arena_tapped(world_pos: Vector2)

const THUMB_OFFSET := Vector2(0, -90.0)

var dragging_card_index: int = -1
var active_touch_id: int = -1

func start_card_drag(hand_index: int, touch_index: int = 0) -> void:
	dragging_card_index = hand_index
	active_touch_id = touch_index

func _input(event: InputEvent) -> void:
	if event is InputEventScreenDrag:
		if dragging_card_index != -1 and event.index == active_touch_id:
			emit_signal("card_drag_moved", dragging_card_index, event.position + THUMB_OFFSET)

	elif event is InputEventScreenTouch:
		if not event.pressed:
			if dragging_card_index != -1 and event.index == active_touch_id:
				var idx := dragging_card_index
				dragging_card_index = -1
				active_touch_id = -1
				emit_signal("card_drag_released", idx, event.position + THUMB_OFFSET)
		else:
			if dragging_card_index == -1 and event.position.y < 540.0 and event.position.y > 70.0:
				emit_signal("arena_tapped", event.position)
