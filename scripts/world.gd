extends Node3D

const PLAYER_SCRIPT = preload("res://scripts/player.gd")
const JOYSTICK_SCRIPT = preload("res://scripts/mobile_joystick.gd")
const WORLD_RADIUS := 20
const BLOCK_SIZE := 1.0

var player: CharacterBody3D
var block_materials: Array[StandardMaterial3D] = []
var resource_counts := {"Dirt": 0, "Stone": 0}
var destroyed_block_positions: Array[Vector3] = []
const INVENTORY_STACK_SIZE := 99
var inventory_panel: PanelContainer
var inventory_slot_grid: GridContainer
var inventory_title_label: Label
var inventory_subtitle_label: Label
var backpack_owned := false
var inventory_contents_label: Label
var inventory_slots: Array[Button] = []
var resource_label: Label
var status_label: Label
var survival_label: Label
var autosave_elapsed := 0.0
const AUTOSAVE_INTERVAL := 1.0
const SAVE_PATH := "user://blockworld_save.cfg"

func _ready() -> void:
	_create_materials()
	_create_environment()
	_generate_starter_terrain()
	_create_player()
	_create_hud()
	_load_game()

func _create_materials() -> void:
	var colors := [
		Color(0.22, 0.52, 0.24),
		Color(0.38, 0.27, 0.17),
		Color(0.42, 0.44, 0.47),
		Color(0.18, 0.36, 0.68),
		Color(0.16, 0.17, 0.19), # Coal
		Color(0.72, 0.36, 0.19), # Copper
		Color(0.70, 0.58, 0.43), # Iron
		Color(0.78, 0.68, 0.24), # Gold
		Color(0.72, 0.77, 0.82), # Silver
		Color(0.48, 0.70, 0.76)  # Tin
	]
	for index in range(colors.size()):
		var material := StandardMaterial3D.new()
		material.albedo_color = Color.WHITE
		material.albedo_texture = _create_block_texture(colors[index], index)
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		material.roughness = 0.92 if index < 4 else 0.62
		material.metallic = 0.18 if index >= 5 else 0.0
		block_materials.append(material)

func _create_block_texture(base_color: Color, texture_seed: int) -> Texture2D:
	# Small deterministic pixel textures add visible surface variation without external assets.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7301 + texture_seed * 997
	var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var cells: Array[float] = []
	for cell_index in range(64):
		cells.append(rng.randf_range(0.82, 1.16))
	for y in range(64):
		for x in range(64):
			var cell_variation: float = cells[int(y / 8) * 8 + int(x / 8)]
			var pixel_variation := rng.randf_range(0.90, 1.10)
			var variation: float = cell_variation * pixel_variation
			var pixel_color := Color(
				clampf(base_color.r * variation, 0.0, 1.0),
				clampf(base_color.g * variation, 0.0, 1.0),
				clampf(base_color.b * variation, 0.0, 1.0),
				1.0
			)
			if texture_seed >= 4 and rng.randf() < 0.045:
				pixel_color = pixel_color.lerp(Color.WHITE, 0.28)
			image.set_pixel(x, y, pixel_color)
	return ImageTexture.create_from_image(image)

func _create_environment() -> void:
	var world_env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.12, 0.28, 0.48)
	sky_material.sky_horizon_color = Color(0.58, 0.73, 0.84)
	sky_material.ground_bottom_color = Color(0.12, 0.16, 0.19)
	sky_material.ground_horizon_color = Color(0.42, 0.52, 0.58)
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.62, 0.72, 0.86)
	environment.ambient_light_energy = 0.82
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# Very light distance haze gives the island depth while staying inexpensive on mobile.
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.58, 0.70, 0.80)
	environment.fog_density = 0.004
	world_env.environment = environment
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -32, 0)
	sun.light_color = Color(1.0, 0.94, 0.82)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 42.0
	sun.shadow_bias = 0.06
	add_child(sun)

func _generate_starter_terrain() -> void:
	# A shallow underground layer gives the first ore deposits a real place to spawn.
	for x in range(-WORLD_RADIUS, WORLD_RADIUS + 1):
		for z in range(-WORLD_RADIUS, WORLD_RADIUS + 1):
			var distance := Vector2(x, z).length()
			if distance > WORLD_RADIUS:
				continue
			var hill := int(round(sin(float(x) * 0.32) * 1.2 + cos(float(z) * 0.27) * 1.0))
			var top_y := maxi(0, hill)
			for y in range(-4, top_y + 1):
				var material_index := 0 if y == top_y else (1 if y >= -1 else 2)
				var resource_name := ""
				if y <= -2:
					resource_name = _pick_ore_for_position(Vector3i(x, y, z))
					if resource_name != "":
						material_index = _ore_material_index(resource_name)
				_add_block(Vector3(x, y, z), material_index, resource_name)

func _pick_ore_for_position(block_position: Vector3i) -> String:
	# Deterministic placement: the same world coordinates always produce the same ore.
	var roll := absi(hash(block_position)) % 10000
	if roll < 150:
		return "Coal"
	if roll < 270:
		return "Copper"
	if roll < 370:
		return "Iron"
	if roll < 450:
		return "Tin"
	if roll < 510:
		return "Silver"
	if roll < 550:
		return "Gold"
	return ""

func _ore_material_index(resource_name: String) -> int:
	match resource_name:
		"Coal": return 4
		"Copper": return 5
		"Iron": return 6
		"Gold": return 7
		"Silver": return 8
		"Tin": return 9
	return 2

func _add_block(block_position: Vector3, material_index: int, resource_name: String = "") -> void:
	var body := StaticBody3D.new()
	body.position = block_position
	body.set_meta("is_block", true)
	body.set_meta("material_index", material_index)
	if resource_name != "":
		body.set_meta("resource_name", resource_name)

	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE * BLOCK_SIZE
	mesh_instance.mesh = mesh
	# Each block gets its own material so mining damage is local to that block.
	var block_material := block_materials[material_index].duplicate() as StandardMaterial3D
	mesh_instance.material_override = block_material
	body.set_meta("mining_hits", 0)
	body.set_meta("base_color", block_material.albedo_color)
	body.add_child(mesh_instance)

	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3.ONE * BLOCK_SIZE
	collision.shape = shape
	body.add_child(collision)
	add_child(body)

func _create_player() -> void:
	player = CharacterBody3D.new()
	player.set_script(PLAYER_SCRIPT)
	add_child(player)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_mine_target_block()

func _mine_target_block() -> void:
	if player == null or player.get("camera") == null:
		return
	var camera := player.get("camera") as Camera3D
	var origin := camera.global_position
	var end := origin + (-camera.global_transform.basis.z * 5.5)
	var query := PhysicsRayQueryParameters3D.create(origin, end)
	query.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		_set_status("No block in reach")
		return
	var collider := hit.get("collider") as Node
	if collider == null or not collider.has_meta("is_block"):
		_set_status("Aim at a block")
		return
	var mining_hits := int(collider.get_meta("mining_hits", 0)) + 1
	collider.set_meta("mining_hits", mining_hits)
	var mesh_instance := collider.get_node_or_null("MeshInstance3D") as MeshInstance3D
	var block_material := mesh_instance.material_override as StandardMaterial3D if mesh_instance else null
	var base_color: Color = collider.get_meta("base_color", Color.WHITE)
	if block_material:
		var damage_ratio := float(mining_hits) / 3.0
		block_material.albedo_color = base_color.lerp(Color(0.18, 0.12, 0.10), damage_ratio * 0.72)
	_update_block_cracks(collider, mining_hits)
	if mining_hits < 3:
		_set_status("Mining... %d/3" % mining_hits)
		return
	var block_position: Vector3 = collider.global_position
	destroyed_block_positions.append(block_position)
	var material_index := int(collider.get_meta("material_index", 0))
	var resource_name := str(collider.get_meta("resource_name", ""))
	if resource_name == "":
		resource_name = "Stone" if material_index == 2 else "Dirt"
	_spawn_block_break_particles(block_position, material_index)
	collider.queue_free()
	_spawn_resource_drop(block_position + Vector3(0, 0.55, 0), resource_name)
	_save_game()
	_set_status(resource_name + " block broken — collect the drop")

func _update_block_cracks(block: Node, stage: int) -> void:
	var overlay := block.get_node_or_null("CrackOverlay") as MeshInstance3D
	if overlay == null:
		overlay = MeshInstance3D.new()
		overlay.name = "CrackOverlay"
		var overlay_mesh := BoxMesh.new()
		overlay_mesh.size = Vector3.ONE * (BLOCK_SIZE + 0.018)
		overlay.mesh = overlay_mesh
		var crack_material := StandardMaterial3D.new()
		crack_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		crack_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		crack_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		crack_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		overlay.material_override = crack_material
		block.add_child(overlay)
	var material := overlay.material_override as StandardMaterial3D
	material.albedo_texture = _create_crack_texture(mini(stage, 2))

func _create_crack_texture(stage: int) -> Texture2D:
	var crack_image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	crack_image.fill(Color(1, 1, 1, 0))
	_draw_crack_segment(crack_image, Vector2i(32, 32), Vector2i(22, 20))
	_draw_crack_segment(crack_image, Vector2i(22, 20), Vector2i(27, 9))
	_draw_crack_segment(crack_image, Vector2i(32, 32), Vector2i(43, 23))
	_draw_crack_segment(crack_image, Vector2i(43, 23), Vector2i(49, 12))
	if stage >= 2:
		_draw_crack_segment(crack_image, Vector2i(22, 20), Vector2i(11, 16))
		_draw_crack_segment(crack_image, Vector2i(32, 32), Vector2i(29, 46))
		_draw_crack_segment(crack_image, Vector2i(29, 46), Vector2i(19, 54))
		_draw_crack_segment(crack_image, Vector2i(43, 23), Vector2i(53, 34))
		_draw_crack_segment(crack_image, Vector2i(32, 32), Vector2i(47, 48))
	return ImageTexture.create_from_image(crack_image)

func _draw_crack_segment(image: Image, start: Vector2i, finish: Vector2i) -> void:
	var x := start.x
	var y := start.y
	var dx := absi(finish.x - start.x)
	var sx := 1 if start.x < finish.x else -1
	var dy := -absi(finish.y - start.y)
	var sy := 1 if start.y < finish.y else -1
	var error := dx + dy
	while true:
		for offset_x in range(-1, 2):
			for offset_y in range(-1, 2):
				var pixel_x := x + offset_x
				var pixel_y := y + offset_y
				if pixel_x >= 0 and pixel_x < 64 and pixel_y >= 0 and pixel_y < 64:
					image.set_pixel(pixel_x, pixel_y, Color(0.06, 0.045, 0.035, 0.96))
		if x == finish.x and y == finish.y:
			break
		var doubled_error := 2 * error
		if doubled_error >= dy:
			error += dy
			x += sx
		if doubled_error <= dx:
			error += dx
			y += sy

func _spawn_resource_drop(drop_position: Vector3, resource_name: String) -> void:
	var drop := Area3D.new()
	drop.name = resource_name + "Drop"
	drop.position = drop_position
	drop.collision_layer = 0
	drop.collision_mask = 1
	drop.add_to_group("resource_drops")
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.30, 0.30, 0.30)
	mesh_instance.mesh = mesh
	var texture_index := 0
	match resource_name:
		"Stone": texture_index = 2
		"Coal": texture_index = 4
		"Copper": texture_index = 5
		"Iron": texture_index = 6
		"Gold": texture_index = 7
		"Silver": texture_index = 8
		"Tin": texture_index = 9
	var material := block_materials[texture_index].duplicate() as StandardMaterial3D
	material.roughness = 0.72
	mesh_instance.material_override = material
	mesh_instance.rotation_degrees = Vector3(18, 28, 12)
	drop.add_child(mesh_instance)
	var collision := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.8
	collision.shape = shape
	drop.add_child(collision)
	drop.set_meta("resource_name", resource_name)
	drop.set_meta("rest_y", drop_position.y)
	drop.set_meta("bob_phase", float(abs(hash(drop_position))) * 0.001)
	drop.body_entered.connect(_on_drop_body_entered.bind(resource_name, drop))
	add_child(drop)

func _on_drop_body_entered(body: Node3D, resource_name: String, drop: Area3D) -> void:
	if body != player:
		return
	var current_count := int(resource_counts.get(resource_name, 0))
	if current_count % INVENTORY_STACK_SIZE == 0 and _inventory_used_slots() >= _inventory_capacity():
		_set_status("Inventory is full! Make room first")
		return
	resource_counts[resource_name] = current_count + 1
	drop.remove_from_group("resource_drops")
	drop.queue_free()
	_save_game()
	_update_resource_label()
	_update_inventory_contents()
	_set_status("Collected " + resource_name + "!")

func _update_resource_label() -> void:
	if resource_label:
		var entries: Array[String] = []
		for item_name in resource_counts.keys():
			var amount := int(resource_counts[item_name])
			if amount > 0:
				entries.append("%s: %d" % [str(item_name).to_upper(), amount])
		resource_label.text = "    ".join(entries) if not entries.is_empty() else "RESOURCES: 0"

func _inventory_used_slots() -> int:
	var used := 0
	for item_name in resource_counts:
		var amount := int(resource_counts[item_name])
		if amount > 0:
			used += int(ceil(float(amount) / float(INVENTORY_STACK_SIZE)))
	return used

func _update_inventory_contents() -> void:
	if inventory_slots.is_empty():
		return
	var ordered_items := ["Dirt", "Stone", "Coal", "Copper", "Iron", "Gold", "Silver", "Tin"]
	var slot_index := 0
	for item_name in ordered_items:
		var amount := int(resource_counts.get(item_name, 0))
		while amount > 0 and slot_index < inventory_slots.size():
			var stack_amount := mini(amount, INVENTORY_STACK_SIZE)
			inventory_slots[slot_index].text = "%s\n×%d" % [item_name.to_upper(), stack_amount]
			amount -= stack_amount
			slot_index += 1
	while slot_index < inventory_slots.size():
		inventory_slots[slot_index].text = ""
		slot_index += 1
	if inventory_contents_label:
		inventory_contents_label.text = "SLOTS  %d / %d" % [_inventory_used_slots(), _inventory_capacity()]

func _toggle_inventory() -> void:
	if inventory_panel == null:
		return
	var opening := not inventory_panel.visible
	inventory_panel.visible = opening
	get_tree().paused = opening
	if opening:
		_update_inventory_contents()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _set_status(message: String) -> void:
	if status_label:
		status_label.text = message

func _process(delta: float) -> void:
	autosave_elapsed += delta
	if autosave_elapsed >= AUTOSAVE_INTERVAL:
		autosave_elapsed = 0.0
		_save_game()
	var animation_time := Time.get_ticks_msec() * 0.001
	for drop in get_tree().get_nodes_in_group("resource_drops"):
		if is_instance_valid(drop) and drop is Area3D:
			var rest_y := float(drop.get_meta("rest_y", drop.position.y))
			var phase := float(drop.get_meta("bob_phase", 0.0))
			drop.position.y = rest_y + sin(animation_time * 2.2 + phase) * 0.075
			drop.rotate_y(delta * 1.35)
	if survival_label and player:
		survival_label.text = "HP %d   HUNGER %d   THIRST %d   FATIGUE %d" % [
			roundi(player.health),
			roundi(player.hunger),
			roundi(player.thirst),
			roundi(player.fatigue)
		]


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()

func _load_game() -> void:
	# Validate the restored spawn after the physics server has synchronized the world.
	call_deferred("_validate_player_spawn")
	var save_data := ConfigFile.new()
	if save_data.load(SAVE_PATH) != OK:
		return
	backpack_owned = bool(save_data.get_value("inventory", "backpack_owned", false))
	var saved_inventory: Variant = save_data.get_value("inventory", "items", resource_counts)
	if saved_inventory is Dictionary:
		resource_counts.clear()
		for item_name in saved_inventory:
			resource_counts[str(item_name)] = maxi(0, int(saved_inventory[item_name]))
	if not resource_counts.has("Dirt"):
		resource_counts["Dirt"] = 0
	if not resource_counts.has("Stone"):
		resource_counts["Stone"] = 0
	var saved_blocks: Variant = save_data.get_value("world", "destroyed_blocks", [])
	if saved_blocks is Array:
		destroyed_block_positions.clear()
		for saved_block in saved_blocks:
			if saved_block is Vector3:
				destroyed_block_positions.append(saved_block)
		for child in get_children():
			if child is StaticBody3D and child.has_meta("is_block") and child.position in destroyed_block_positions:
				child.queue_free()
	if player:
		player.health = clampf(float(save_data.get_value("player", "health", 100.0)), 0.0, 100.0)
		player.hunger = clampf(float(save_data.get_value("player", "hunger", 100.0)), 0.0, 100.0)
		player.thirst = clampf(float(save_data.get_value("player", "thirst", 100.0)), 0.0, 100.0)
		player.fatigue = clampf(float(save_data.get_value("player", "fatigue", 0.0)), 0.0, 100.0)
		player.oxygen = clampf(float(save_data.get_value("player", "oxygen", 100.0)), 0.0, 100.0)
		player.body_temperature = float(save_data.get_value("player", "body_temperature", 36.8))
		var saved_position: Variant = save_data.get_value("player", "position", player.position)
		if saved_position is Vector3:
			player.position = saved_position
		player.rotation = save_data.get_value("player", "rotation", player.rotation)
		player.pitch = float(save_data.get_value("player", "pitch", player.pitch))
	var saved_drops: Variant = save_data.get_value("world", "drops", [])
	if saved_drops is Array:
		for saved_drop in saved_drops:
			if saved_drop is Dictionary and saved_drop.has("item") and saved_drop.has("position") and saved_drop["position"] is Vector3:
				_spawn_resource_drop(saved_drop["position"], str(saved_drop["item"]))
	_update_resource_label()
	_update_inventory_contents()
	_set_status("Saved progress loaded")

func _validate_player_spawn() -> void:
	await get_tree().physics_frame
	if player == null or not is_instance_valid(player):
		return
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.36
	capsule.height = 1.72
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.transform = Transform3D(Basis(), player.global_position + Vector3(0, 0.86, 0))
	query.collision_mask = 1
	query.exclude = [player.get_rid()]
	query.margin = 0.04
	var overlaps := get_world_3d().direct_space_state.intersect_shape(query, 8)
	var outside_starter_world := Vector2(player.global_position.x, player.global_position.z).length() > float(WORLD_RADIUS - 3)
	if not overlaps.is_empty() or outside_starter_world or player.global_position.y < -6.0:
		player.global_position = Vector3(0, 3.4, 0)
		player.velocity = Vector3.ZERO
		player.pitch = 0.0
		player.camera.rotation.x = 0.0
		_set_status("Safe spawn restored")

func _save_game() -> void:
	if player == null:
		return
	var save_data := ConfigFile.new()
	# Dictionary-based saving automatically includes every resource added later.
	save_data.set_value("inventory", "items", resource_counts.duplicate(true))
	save_data.set_value("inventory", "backpack_owned", backpack_owned)
	save_data.set_value("world", "destroyed_blocks", destroyed_block_positions.duplicate())
	var saved_drops: Array[Dictionary] = []
	for drop in get_tree().get_nodes_in_group("resource_drops"):
		if is_instance_valid(drop) and drop is Area3D:
			saved_drops.append({"item": str(drop.get_meta("resource_name", "Dirt")), "position": drop.global_position})
	save_data.set_value("world", "drops", saved_drops)
	save_data.set_value("player", "health", player.health)
	save_data.set_value("player", "hunger", player.hunger)
	save_data.set_value("player", "thirst", player.thirst)
	save_data.set_value("player", "fatigue", player.fatigue)
	save_data.set_value("player", "oxygen", player.oxygen)
	save_data.set_value("player", "body_temperature", player.body_temperature)
	save_data.set_value("player", "position", player.position)
	save_data.set_value("player", "rotation", player.rotation)
	save_data.set_value("player", "pitch", player.pitch)
	if save_data.save(SAVE_PATH) != OK:
		_set_status("Save failed — progress may not be stored")

func _create_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "GameHUD"
	add_child(layer)

	var root := Control.new()
	root.name = "HUDRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	var top_panel := PanelContainer.new()
	top_panel.position = Vector2(18, 16)
	top_panel.custom_minimum_size = Vector2(292, 112)
	top_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.025, 0.055, 0.095, 0.88), Color(0.10, 0.72, 0.88, 0.85), 15, 2))
	root.add_child(top_panel)

	var stats := VBoxContainer.new()
	stats.add_theme_constant_override("separation", 5)
	top_panel.add_child(stats)
	var title := Label.new()
	title.text = "BLOCKWORLD  /  SURVIVAL"
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", Color(0.55, 0.91, 1.0))
	stats.add_child(title)

	survival_label = Label.new()
	survival_label.text = "HP 100   FOOD 100   WATER 100"
	survival_label.add_theme_font_size_override("font_size", 14)
	survival_label.add_theme_color_override("font_color", Color(0.94, 0.97, 1.0))
	stats.add_child(survival_label)

	resource_label = Label.new()
	resource_label.text = "DIRT 0     STONE 0"
	resource_label.add_theme_font_size_override("font_size", 13)
	resource_label.add_theme_color_override("font_color", Color(0.58, 0.83, 0.91))
	stats.add_child(resource_label)

	var crosshair := Label.new()
	crosshair.text = "+"
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	crosshair.position = Vector2(-8, -17)
	crosshair.add_theme_font_size_override("font_size", 30)
	crosshair.add_theme_color_override("font_color", Color(0.88, 0.97, 1.0, 0.92))
	root.add_child(crosshair)

	status_label = Label.new()
	status_label.text = "Explore • Mine • Build"
	status_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	status_label.position = Vector2(-150, -118)
	status_label.size = Vector2(300, 32)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.add_theme_font_size_override("font_size", 14)
	status_label.add_theme_color_override("font_color", Color(0.88, 0.96, 1.0))
	root.add_child(status_label)

	var joystick := Control.new()
	joystick.name = "VirtualJoystick"
	joystick.set_script(JOYSTICK_SCRIPT)
	joystick.anchor_left = 0.0
	joystick.anchor_top = 1.0
	joystick.anchor_right = 0.0
	joystick.anchor_bottom = 1.0
	joystick.offset_left = 22
	joystick.offset_top = -206
	joystick.offset_right = 206
	joystick.offset_bottom = -22
	joystick.z_index = 5
	root.add_child(joystick)
	joystick.vector_changed.connect(player.set_touch_move_vector)

	_create_hotbar(root)
	_add_jump_button(root)
	_add_mine_button(root)
	_create_inventory_ui(layer)

func _make_panel_style(fill: Color, border_color: Color, corner_radius: int = 12, border_width: int = 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border_color
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(corner_radius)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	return style

func _style_game_button(button: Button, accent: Color) -> void:
	button.add_theme_stylebox_override("normal", _make_panel_style(Color(0.025, 0.065, 0.11, 0.88), accent, 18, 2))
	button.add_theme_stylebox_override("hover", _make_panel_style(Color(0.055, 0.13, 0.19, 0.96), accent.lightened(0.15), 18, 2))
	button.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.08, 0.22, 0.29, 0.98), accent, 18, 3))
	button.add_theme_color_override("font_color", Color(0.93, 0.98, 1.0))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_font_size_override("font_size", 16)

func _create_hotbar(root: Control) -> void:
	var hotbar_panel := PanelContainer.new()
	hotbar_panel.name = "Hotbar"
	hotbar_panel.anchor_left = 0.5
	hotbar_panel.anchor_top = 1.0
	hotbar_panel.anchor_right = 0.5
	hotbar_panel.anchor_bottom = 1.0
	hotbar_panel.offset_left = -258
	hotbar_panel.offset_top = -88
	hotbar_panel.offset_right = 258
	hotbar_panel.offset_bottom = -12
	hotbar_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.015, 0.035, 0.065, 0.9), Color(0.12, 0.60, 0.78, 0.82), 13, 2))
	root.add_child(hotbar_panel)

	var slots := HBoxContainer.new()
	slots.add_theme_constant_override("separation", 5)
	hotbar_panel.add_child(slots)
	var slot_names := ["DIRT", "STONE", "COAL", "COPPER", "IRON", "GOLD", "BAG"]
	for index in range(slot_names.size()):
		var slot := Button.new()
		slot.text = slot_names[index]
		slot.custom_minimum_size = Vector2(64, 54)
		slot.add_theme_font_size_override("font_size", 11)
		var slot_accent := Color(1.0, 0.72, 0.20) if index == 0 else Color(0.18, 0.58, 0.76)
		_style_game_button(slot, slot_accent)
		slots.add_child(slot)

func _inventory_capacity() -> int:
	# The player starts with 9 personal slots. A real backpack expands this to 24.
	return 24 if backpack_owned else 9

func _set_backpack_owned(owned: bool) -> void:
	if backpack_owned == owned:
		return
	backpack_owned = owned
	_rebuild_inventory_slots()
	_update_inventory_contents()
	_save_game()

func _rebuild_inventory_slots() -> void:
	if inventory_slot_grid == null:
		return
	for slot in inventory_slots:
		slot.queue_free()
	inventory_slots.clear()
	for index in range(_inventory_capacity()):
		var slot := Button.new()
		slot.name = "InventorySlot_%02d" % index
		slot.text = ""
		slot.custom_minimum_size = Vector2(0, 68)
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
		slot.add_theme_font_size_override("font_size", 14)
		slot.add_theme_color_override("font_color", Color(0.97, 0.94, 0.86))
		slot.add_theme_stylebox_override("normal", _make_panel_style(Color(0.19, 0.16, 0.12, 1.0), Color(0.48, 0.40, 0.30), 5, 2))
		slot.add_theme_stylebox_override("hover", _make_panel_style(Color(0.27, 0.22, 0.16, 1.0), Color(0.96, 0.75, 0.39), 5, 2))
		inventory_slot_grid.add_child(slot)
		inventory_slots.append(slot)
	if inventory_title_label:
		inventory_title_label.text = "BACKPACK" if backpack_owned else "POCKET INVENTORY"
	if inventory_subtitle_label:
		inventory_subtitle_label.text = "EXPANDED STORAGE" if backpack_owned else "NO BACKPACK  •  BASIC STORAGE"

func _create_inventory_ui(layer: CanvasLayer) -> void:
	var bag_button := Button.new()
	bag_button.name = "OpenBackpackButton"
	bag_button.text = "BAG"
	bag_button.size = Vector2(88, 48)
	bag_button.anchor_left = 1.0
	bag_button.anchor_top = 0.0
	bag_button.anchor_right = 1.0
	bag_button.anchor_bottom = 0.0
	bag_button.offset_left = -108
	bag_button.offset_top = 18
	bag_button.offset_right = -20
	bag_button.offset_bottom = 66
	_style_game_button(bag_button, Color(0.95, 0.66, 0.20))
	bag_button.pressed.connect(_toggle_inventory)
	layer.add_child(bag_button)

	inventory_panel = PanelContainer.new()
	inventory_panel.name = "InventoryPanel"
	inventory_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inventory_panel.visible = false
	inventory_panel.z_index = 30
	inventory_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	inventory_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	inventory_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.075, 0.065, 0.052, 0.985), Color(0.72, 0.56, 0.32), 0, 3))
	layer.add_child(inventory_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	inventory_panel.add_child(margin)

	var inventory_box := VBoxContainer.new()
	inventory_box.add_theme_constant_override("separation", 10)
	margin.add_child(inventory_box)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	inventory_box.add_child(header)

	inventory_title_label = Label.new()
	inventory_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inventory_title_label.add_theme_font_size_override("font_size", 25)
	inventory_title_label.add_theme_color_override("font_color", Color(0.98, 0.86, 0.65))
	header.add_child(inventory_title_label)

	var close_button := Button.new()
	close_button.text = "✕"
	close_button.custom_minimum_size = Vector2(52, 48)
	_style_game_button(close_button, Color(0.86, 0.39, 0.27))
	close_button.pressed.connect(_toggle_inventory)
	header.add_child(close_button)

	inventory_subtitle_label = Label.new()
	inventory_subtitle_label.add_theme_font_size_override("font_size", 12)
	inventory_subtitle_label.add_theme_color_override("font_color", Color(0.76, 0.70, 0.59))
	inventory_box.add_child(inventory_subtitle_label)

	inventory_contents_label = Label.new()
	inventory_contents_label.add_theme_font_size_override("font_size", 14)
	inventory_contents_label.add_theme_color_override("font_color", Color(0.95, 0.88, 0.73))
	inventory_box.add_child(inventory_contents_label)

	var divider := HSeparator.new()
	inventory_box.add_child(divider)

	inventory_slot_grid = GridContainer.new()
	inventory_slot_grid.name = "InventorySlotGrid"
	inventory_slot_grid.columns = 3 if not backpack_owned else 4
	inventory_slot_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inventory_slot_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inventory_slot_grid.add_theme_constant_override("h_separation", 8)
	inventory_slot_grid.add_theme_constant_override("v_separation", 8)
	inventory_box.add_child(inventory_slot_grid)

	var footer := Label.new()
	footer.text = "Close the inventory to return to the world"
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.add_theme_font_size_override("font_size", 12)
	footer.add_theme_color_override("font_color", Color(0.68, 0.64, 0.56))
	inventory_box.add_child(footer)

	_rebuild_inventory_slots()
	_update_inventory_contents()

func _add_touch_button(layer: CanvasLayer, caption: String, offset: Vector2, button_size: Vector2, direction: String) -> void:
	var button := Button.new()
	button.text = caption
	button.size = button_size
	button.anchor_left = 0.0
	button.anchor_top = 1.0
	button.anchor_right = 0.0
	button.anchor_bottom = 1.0
	button.offset_left = offset.x
	button.offset_top = offset.y
	button.offset_right = offset.x + button_size.x
	button.offset_bottom = offset.y + button_size.y
	button.modulate = Color(1, 1, 1, 0.78)
	button.add_theme_font_size_override("font_size", 26)
	button.button_down.connect(_on_touch_direction.bind(direction, true))
	button.button_up.connect(_on_touch_direction.bind(direction, false))
	layer.add_child(button)

func _add_jump_button(layer: Control) -> void:
	var button := Button.new()
	button.text = "JUMP"
	button.size = Vector2(100, 76)
	button.anchor_left = 1.0
	button.anchor_top = 1.0
	button.anchor_right = 1.0
	button.anchor_bottom = 1.0
	button.offset_left = -126
	button.offset_top = -112
	button.offset_right = -26
	button.offset_bottom = -36
	_style_game_button(button, Color(0.12, 0.82, 0.94))
	button.pressed.connect(_on_touch_jump)
	layer.add_child(button)

func _on_touch_direction(direction: String, pressed: bool) -> void:
	if player and player.has_method("set_touch_direction"):
		player.set_touch_direction(direction, pressed)

func _on_touch_jump() -> void:
	if player and player.has_method("request_touch_jump"):
		player.request_touch_jump()

func _add_mine_button(layer: Control) -> void:
	var button := Button.new()
	button.text = "MINE"
	button.size = Vector2(100, 68)
	button.anchor_left = 1.0
	button.anchor_top = 1.0
	button.anchor_right = 1.0
	button.anchor_bottom = 1.0
	button.offset_left = -126
	button.offset_top = -194
	button.offset_right = -26
	button.offset_bottom = -126
	_style_game_button(button, Color(1.0, 0.70, 0.22))
	button.pressed.connect(_mine_target_block)
	layer.add_child(button)

func _spawn_block_break_particles(break_position: Vector3, material_index: int) -> void:
	# A small one-shot burst keeps the block-break effect lightweight on mobile.
	var particles := CPUParticles3D.new()
	particles.name = "BlockBreakDust"
	particles.amount = 12
	particles.lifetime = 0.55
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.emitting = false
	particles.visibility_aabb = AABB(Vector3(-2, -2, -2), Vector3(4, 4, 4))

	var effect_color := Color(0.48, 0.34, 0.22, 0.9) if material_index != 2 else Color(0.58, 0.61, 0.65, 0.9)
	# CPUParticles3D exposes particle controls directly; it does not use ParticleProcessMaterial.
	particles.direction = Vector3(0, 1, 0)
	particles.spread = 180.0
	particles.initial_velocity_min = 1.0
	particles.initial_velocity_max = 2.4
	particles.gravity = Vector3(0, -5.5, 0)
	particles.scale_amount_min = 0.07
	particles.scale_amount_max = 0.13
	particles.color = effect_color

	var particle_mesh := BoxMesh.new()
	particle_mesh.size = Vector3(0.11, 0.11, 0.11)
	var particle_mesh_material := StandardMaterial3D.new()
	particle_mesh_material.albedo_color = effect_color
	particle_mesh_material.roughness = 1.0
	particle_mesh.material = particle_mesh_material
	particles.draw_pass_1 = particle_mesh

	add_child(particles)
	particles.global_position = break_position
	particles.finished.connect(particles.queue_free)
	particles.emitting = true

