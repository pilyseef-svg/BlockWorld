extends Node3D

const PLAYER_SCRIPT = preload("res://scripts/player.gd")
const WORLD_RADIUS := 12
const BLOCK_SIZE := 1.0

var player: CharacterBody3D
var block_materials: Array[StandardMaterial3D] = []

func _ready() -> void:
	_create_materials()
	_create_environment()
	_generate_starter_terrain()
	_create_player()
	_create_hud()

func _create_materials() -> void:
	for color in [
		Color(0.22, 0.52, 0.24),
		Color(0.38, 0.27, 0.17),
		Color(0.42, 0.44, 0.47),
		Color(0.18, 0.36, 0.68)
	]:
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 1.0
		block_materials.append(material)

func _create_environment() -> void:
	var world_env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	environment.sky.sky_material = ProceduralSkyMaterial.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.62, 0.70, 0.82)
	environment.ambient_light_energy = 0.65
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world_env.environment = environment
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -32, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	add_child(sun)

func _generate_starter_terrain() -> void:
	# First playable test area: a small grassy voxel island with a stone layer.
	for x in range(-WORLD_RADIUS, WORLD_RADIUS + 1):
		for z in range(-WORLD_RADIUS, WORLD_RADIUS + 1):
			var distance := Vector2(x, z).length()
			if distance > WORLD_RADIUS:
				continue
			var hill := int(round(sin(float(x) * 0.32) * 1.2 + cos(float(z) * 0.27) * 1.0))
			var top_y := maxi(0, hill)
			for y in range(-2, top_y + 1):
				var material_index := 0 if y == top_y else (1 if y >= -1 else 2)
				_add_block(Vector3(x, y, z), material_index)

func _add_block(block_position: Vector3, material_index: int) -> void:
	var body := StaticBody3D.new()
	body.position = block_position
	body.set_meta("is_block", true)

	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE * BLOCK_SIZE
	mesh_instance.mesh = mesh
	mesh_instance.material_override = block_materials[material_index]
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

func _create_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	var label := Label.new()
	label.text = "BLOCKWORLD  |  Prototype"
	label.position = Vector2(18, 16)
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", Color.WHITE)
	layer.add_child(label)

	var crosshair := Label.new()
	crosshair.text = "+"
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	crosshair.position = Vector2(-8, -16)
	crosshair.add_theme_font_size_override("font_size", 28)
	crosshair.add_theme_color_override("font_color", Color.WHITE)
	layer.add_child(crosshair)

	# Touch controls: a four-button movement pad and a jump button.
	_add_touch_button(layer, "↑", Vector2(78, -190), Vector2(64, 64), "forward")
	_add_touch_button(layer, "↓", Vector2(78, -62), Vector2(64, 64), "backward")
	_add_touch_button(layer, "←", Vector2(10, -126), Vector2(64, 64), "left")
	_add_touch_button(layer, "→", Vector2(146, -126), Vector2(64, 64), "right")
	_add_jump_button(layer)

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

func _add_jump_button(layer: CanvasLayer) -> void:
	var button := Button.new()
	button.text = "JUMP"
	button.size = Vector2(104, 76)
	button.anchor_left = 1.0
	button.anchor_top = 1.0
	button.anchor_right = 1.0
	button.anchor_bottom = 1.0
	button.offset_left = -132
	button.offset_top = -112
	button.offset_right = -28
	button.offset_bottom = -36
	button.modulate = Color(1, 1, 1, 0.82)
	button.add_theme_font_size_override("font_size", 18)
	button.pressed.connect(_on_touch_jump)
	layer.add_child(button)

func _on_touch_direction(direction: String, pressed: bool) -> void:
	if player and player.has_method("set_touch_direction"):
		player.set_touch_direction(direction, pressed)

func _on_touch_jump() -> void:
	if player and player.has_method("request_touch_jump"):
		player.request_touch_jump()
