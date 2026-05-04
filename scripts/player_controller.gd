extends CharacterBody3D

signal move_requested(step: Vector2i)

@onready var pivot: Node3D = $Pivot

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key_event := event as InputEventKey
	if not key_event.pressed:
		return

	if key_event.is_action_pressed("move_left"):
		move_requested.emit(Vector2i(-1, 0))
	elif key_event.is_action_pressed("move_right"):
		move_requested.emit(Vector2i(1, 0))
	elif key_event.is_action_pressed("move_forward"):
		move_requested.emit(Vector2i(0, -1))
	elif key_event.is_action_pressed("move_back"):
		move_requested.emit(Vector2i(0, 1))

func teleport_to_position(target_position: Vector3) -> void:
	global_position = target_position

func face_step(step: Vector2i) -> void:
	if step == Vector2i.ZERO:
		return
	pivot.rotation.y = atan2(float(step.x), float(step.y))
