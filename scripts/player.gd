extends CharacterBody3D

const WALK_SPEED := 5.0
const JUMP_VELOCITY := 5.5
const LOOK_SENSITIVITY := 0.0025
const GRAVITY := 18.0

var pitch := 0.0
var camera: Camera3D

var touch_forward := false
var touch_backward := false
var touch_left := false
var touch_right := false
var touch_jump_requested := false
var touch_move_vector := Vector2.ZERO
var look_touch_index := -1

# Core survival values. These will later connect to food, water, sleep,
# climate zones, swimming and the illness system.
var health := 100.0
var hunger := 100.0
var thirst := 100.0
var fatigue := 0.0
var oxygen := 100.0
var body_temperature := 36.8

func _process(delta: float) -> void:
	# Slow, readable survival drain for the first playable survival layer.
	hunger = maxf(0.0, hunger - 0.012 * delta)
	thirst = maxf(0.0, thirst - 0.020 * delta)
	fatigue = minf(100.0, fatigue + 0.010 * delta)
	if hunger <= 0.0 or thirst <= 0.0:
		health = maxf(0.0, health - 0.025 * delta)

func restore_hunger(amount: float) -> void:
	hunger = minf(100.0, hunger + maxf(0.0, amount))

func restore_thirst(amount: float) -> void:
	thirst = minf(100.0, thirst + maxf(0.0, amount))

func recover_fatigue(amount: float) -> void:
	fatigue = maxf(0.0, fatigue - maxf(0.0, amount))

func change_health(amount: float) -> void:
	health = clampf(health + amount, 0.0, 100.0)

func _ready() -> void:
	name = "Player"
	position = Vector3(0, 3, 0)
	var body_shape := CapsuleShape3D.new()
	body_shape.radius = 0.38
	body_shape.height = 1.8
	var collision := CollisionShape3D.new()
	collision.shape = body_shape
	collision.position.y = 0.9
	add_child(collision)

	camera = Camera3D.new()
	camera.name = "Camera3D"
	camera.position.y = 1.55
	camera.current = true
	add_child(camera)

	if not OS.has_feature("mobile"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func set_touch_direction(direction: String, pressed: bool) -> void:
	match direction:
		"forward":
			touch_forward = pressed
		"backward":
			touch_backward = pressed
		"left":
			touch_left = pressed
		"right":
			touch_right = pressed

func request_touch_jump() -> void:
	touch_jump_requested = true

func set_touch_move_vector(value: Vector2) -> void:
	touch_move_vector = value.limit_length(1.0)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_rotate_look(event.relative)
	elif event is InputEventScreenTouch:
		var look_boundary := get_viewport().get_visible_rect().size.x * 0.38
		if event.pressed and event.position.x > look_boundary:
			look_touch_index = event.index
		elif not event.pressed and event.index == look_touch_index:
			look_touch_index = -1
	elif event is InputEventScreenDrag:
		if event.index == look_touch_index:
			_rotate_look(event.relative * 1.8)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _rotate_look(delta: Vector2) -> void:
	rotate_y(-delta.x * LOOK_SENSITIVITY)
	pitch = clampf(pitch - delta.y * LOOK_SENSITIVITY, -1.45, 1.45)
	camera.rotation.x = pitch

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif Input.is_key_pressed(KEY_SPACE) or touch_jump_requested:
		velocity.y = JUMP_VELOCITY
	touch_jump_requested = false

	var input_dir := touch_move_vector
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP) or touch_forward:
		input_dir.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN) or touch_backward:
		input_dir.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT) or touch_left:
		input_dir.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT) or touch_right:
		input_dir.x += 1.0

	input_dir = input_dir.limit_length(1.0)
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	if direction.length() > 0.0:
		velocity.x = direction.x * WALK_SPEED
		velocity.z = direction.z * WALK_SPEED
	else:
		velocity.x = move_toward(velocity.x, 0.0, WALK_SPEED * delta * 5.0)
		velocity.z = move_toward(velocity.z, 0.0, WALK_SPEED * delta * 5.0)

	move_and_slide()
