extends SceneTree

const MAIN_SCENE := preload("res://scenes/main.tscn")
const ORE_NAMES := ["Coal", "Copper", "Iron", "Gold", "Silver", "Tin"]

var failures := 0

func _initialize() -> void:
	call_deferred("_run_integration_test")

func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: " + message)
	else:
		failures += 1
		push_error("FAIL: " + message)

func _run_integration_test() -> void:
	var world := MAIN_SCENE.instantiate()
	root.add_child(world)
	await process_frame
	await physics_frame
	await physics_frame

	var player := world.get("player") as CharacterBody3D
	_check(player != null, "world creates the player")
	if player == null:
		quit(1)
		return

	# Confirm every ore type is actually generated in the starter terrain.
	var generated_counts := {}
	for ore_name in ORE_NAMES:
		generated_counts[ore_name] = 0
	for child in world.get_children():
		if child is StaticBody3D and child.has_meta("resource_name"):
			var name := str(child.get_meta("resource_name"))
			if generated_counts.has(name):
				generated_counts[name] += 1
	for ore_name in ORE_NAMES:
		_check(int(generated_counts[ore_name]) > 0, ore_name + " generates in the world")

	# Mine one block of each ore through the real camera raycast and mining method.
	var camera := player.get("camera") as Camera3D
	var test_position: Vector3 = camera.global_position + Vector3(0, 0, -2.5)
	for ore_name in ORE_NAMES:
		var before_count := int((world.get("resource_counts") as Dictionary).get(ore_name, 0))
		world.call("_add_block", test_position, world.call("_ore_material_index", ore_name), ore_name)
		await physics_frame
		world.call("_mine_target_block")
		world._mine_target_block()
		world._mine_target_block()
		await physics_frame

		var found_drop: Area3D = null
		for drop in get_nodes_in_group("resource_drops"):
			if drop is Area3D and str(drop.get_meta("resource_name", "")) == ore_name:
				if drop.global_position.distance_to(test_position + Vector3(0, 0.55, 0)) < 0.2:
					found_drop = drop
					break
		_check(found_drop != null, ore_name + " mining creates the matching drop")
		if found_drop != null:
			world.call("_on_drop_body_entered", player, ore_name, found_drop)
		await process_frame
		_check(int(world.resource_counts.get(ore_name, 0)) == before_count + 1,
			ore_name + " pickup adds one item to inventory")

	# Verify that the full resource dictionary survives a save/load round trip.
	world.call("_save_game")
	var resource_counts: Dictionary = world.get("resource_counts")
	var expected_counts: Dictionary = resource_counts.duplicate(true)
	resource_counts.clear()
	world.call("_load_game")
	for ore_name in ORE_NAMES:
		_check(int(world.resource_counts.get(ore_name, 0)) == int(expected_counts.get(ore_name, 0)),
			ore_name + " inventory amount survives save/load")

	if failures == 0:
		print("ORE INTEGRATION TEST PASSED")
		quit(0)
	else:
		push_error("ORE INTEGRATION TEST FAILED: %d failure(s)" % failures)
		quit(1)
