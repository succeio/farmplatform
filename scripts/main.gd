extends Node

const GRID_SIZE := 3
const CENTER_INDEX := Vector2i(1, 1)
const TILE_STEP_X := 46.73385
const TILE_STEP_Z := 45.217327
const COLLISION_OFFSET := Vector3(-42.74356, 0.0, -6.7110176)
const GROUND_MESH_OFFSET := Vector3(-42.74356, 14.913242, -6.7110176)
const PLAYER_HEIGHT := 16.0
const RESOURCE_OFFSET := Vector3(-42.74356, 16.913242, -6.7110176)
const RESOURCE_TYPES := [&"Ore_0", &"Ore_1", &"Tree_0"]

const RESOURCE_MESHES := {
	&"Ore_0": preload("res://voxels/Ore_0.vox"),
	&"Ore_1": preload("res://voxels/Ore_1.vox"),
	&"Tree_0": preload("res://voxels/Tree_0.vox")
}

const GROUND_MESHES := {
	&"grass": preload("res://voxels/Ground_0.vox"),
	&"snow": preload("res://voxels/Ground_1_snow.vox")
}

@onready var platforms_root: Node3D = $Platforms
@onready var player = $Player

var visible_origin := Vector2i(-1, -1)
var player_world := Vector2i.ZERO
var player_local := CENTER_INDEX
var harvested_tiles: Dictionary = {}
var inventory := {
	&"Ore_0": 0,
	&"Ore_1": 0,
	&"Tree_0": 0
}
var combo_resource: StringName = &""
var combo_count := 0
var platform_slots: Array[Dictionary] = []

func _ready() -> void:
	player.move_requested.connect(_on_player_move_requested)
	_create_platform_slots()
	_refresh_platforms()
	_place_player()
	_collect_resource(player_world)

func _create_platform_slots() -> void:
	for child in platforms_root.get_children():
		child.queue_free()
	platform_slots.clear()

	for row in range(GRID_SIZE):
		for column in range(GRID_SIZE):
			var slot := _build_platform_slot(row, column)
			platform_slots.append(slot)
			platforms_root.add_child(slot["root"])

func _build_platform_slot(row: int, column: int) -> Dictionary:
	var root := StaticBody3D.new()
	root.name = "Platform_%d_%d" % [row, column]

	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(40.0, 1.0, 40.0)
	collision.shape = shape
	collision.position = COLLISION_OFFSET
	root.add_child(collision)

	var ground_mesh := MeshInstance3D.new()
	ground_mesh.position = GROUND_MESH_OFFSET
	root.add_child(ground_mesh)

	var resource_pivot := Node3D.new()
	resource_pivot.name = "ResourcePivot"
	# Resource meshes need the same local X/Z offset as the platform mesh,
	# otherwise they appear shifted relative to the tile.
	resource_pivot.position = RESOURCE_OFFSET
	root.add_child(resource_pivot)

	var resource_mesh := MeshInstance3D.new()
	resource_mesh.name = "ResourceMesh"
	resource_pivot.add_child(resource_mesh)

	return {
		"root": root,
		"ground_mesh": ground_mesh,
		"resource_mesh": resource_mesh,
		"local": Vector2i(column, row)
	}

func _on_player_move_requested(step: Vector2i) -> void:
	player_world += step
	player_local += step
	player.face_step(step)
	_shift_visible_window_if_needed()
	_refresh_platforms()
	_place_player()
	_collect_resource(player_world)

func _shift_visible_window_if_needed() -> void:
	if player_local.x < 0:
		visible_origin.x += player_local.x
		player_local.x = 0
	elif player_local.x >= GRID_SIZE:
		visible_origin.x += player_local.x - (GRID_SIZE - 1)
		player_local.x = GRID_SIZE - 1

	if player_local.y < 0:
		visible_origin.y += player_local.y
		player_local.y = 0
	elif player_local.y >= GRID_SIZE:
		visible_origin.y += player_local.y - (GRID_SIZE - 1)
		player_local.y = GRID_SIZE - 1

func _refresh_platforms() -> void:
	for slot in platform_slots:
		var local: Vector2i = slot["local"]
		var world_coord := visible_origin + local
		var tile_data := _get_tile_data(world_coord)
		var tile_center := _tile_center_from_local(local)

		slot["root"].position = tile_center - COLLISION_OFFSET
		slot["root"].set_meta("world_coord", world_coord)
		slot["ground_mesh"].mesh = GROUND_MESHES[tile_data["ground_type"]]
		slot["resource_mesh"].mesh = RESOURCE_MESHES[tile_data["resource_type"]]
		slot["resource_mesh"].visible = not tile_data["harvested"]

func _place_player() -> void:
	var target_position := _tile_center_from_local(player_local) + Vector3(0.0, PLAYER_HEIGHT, 0.0)
	player.teleport_to_position(target_position)

func _collect_resource(world_coord: Vector2i) -> void:
	if harvested_tiles.has(world_coord):
		_update_window_title()
		return

	var tile_data := _get_tile_data(world_coord)
	var resource_type: StringName = tile_data["resource_type"]
	harvested_tiles[world_coord] = true
	inventory[resource_type] += 1

	if combo_resource == resource_type:
		combo_count += 1
	else:
		combo_resource = resource_type
		combo_count = 1

	_refresh_platforms()
	_update_window_title()
	print("Collected %s | combo x%d | totals %s" % [resource_type, combo_count, inventory])

func _get_tile_data(world_coord: Vector2i) -> Dictionary:
	var variant_roll := _hash_cell(world_coord, 17)
	var resource_roll := _hash_cell(world_coord, 53)
	var ground_type: StringName = &"grass"
	if variant_roll % 4 == 0:
		ground_type = &"snow"

	return {
		"ground_type": ground_type,
		"resource_type": RESOURCE_TYPES[resource_roll % RESOURCE_TYPES.size()],
		"harvested": harvested_tiles.has(world_coord)
	}

func _tile_center_from_local(local: Vector2i) -> Vector3:
	var x := (float(local.x) - float(CENTER_INDEX.x)) * TILE_STEP_X
	var z := (float(local.y) - float(CENTER_INDEX.y)) * TILE_STEP_Z
	return Vector3(x, 0.0, z)

func _hash_cell(cell: Vector2i, salt: int) -> int:
	var value := int(cell.x * 92837111) ^ int(cell.y * 689287499) ^ salt
	if value < 0:
		value = -value
	return value

func _update_window_title() -> void:
	var combo_text := "none"
	if combo_count > 0:
		combo_text = "%s x%d" % [combo_resource, combo_count]
	var title := "farmplatform | Combo %s | Ore_0: %d | Ore_1: %d | Tree_0: %d" % [
		combo_text,
		inventory[&"Ore_0"],
		inventory[&"Ore_1"],
		inventory[&"Tree_0"]
	]
	DisplayServer.window_set_title(title)
