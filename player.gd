extends CharacterBody3D

@export var walk_speed := 4.2
@export var run_speed := 6.8
@export var mouse_sensitivity := 0.0025
@export var touch_sensitivity := 0.004
@export var gravity := 18.0
@export var max_health := 100
@export var magazine_size := 12

var game: Node
var health := 100
var ammo := 12
var camera: Camera3D
var weapon: MeshInstance3D
var pitch := 0.0
var fire_cooldown := 0.0
var look_finger := -1
var move_finger := -1
var move_origin := Vector2.ZERO
var move_input := Vector2.ZERO
var last_touch := Vector2.ZERO
var touch_look_delta := Vector2.ZERO
var shot_flash := 0.0

func _ready() -> void:
	health = max_health
	ammo = magazine_size
	floor_snap_length = 0.25
	var capsule := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.38
	shape.height = 1.75
	capsule.shape = shape
	capsule.position.y = 0.88
	add_child(capsule)

	camera = Camera3D.new()
	camera.position = Vector3(0, 1.55, 0)
	camera.fov = 78
	add_child(camera)
	_make_weapon()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _make_weapon() -> void:
	weapon = MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.18, 0.16, 0.62)
	weapon.mesh = mesh
	weapon.position = Vector3(0.28, -0.25, -0.55)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.15, 0.14)
	weapon.material_override = mat
	camera.add_child(weapon)
	var barrel := MeshInstance3D.new()
	var barrel_mesh := CylinderMesh.new()
	barrel_mesh.top_radius = 0.035
	barrel_mesh.bottom_radius = 0.035
	barrel_mesh.height = 0.32
	barrel.mesh = barrel_mesh
	barrel.rotation_degrees.x = 90
	barrel.position = Vector3(0.28, -0.22, -0.9)
	barrel.material_override = mat
	camera.add_child(barrel)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			_fire()
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_rotate_view(event.relative * mouse_sensitivity)
	elif event is InputEventKey and event.pressed:
		if event.keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif event.keycode == KEY_E:
			_use()
		elif event.keycode == KEY_R:
			reload_weapon()
	elif event is InputEventScreenTouch:
		if event.pressed:
			if event.position.x < get_viewport().get_visible_rect().size.x * 0.42 and move_finger == -1:
				move_finger = event.index
				move_origin = event.position
			elif look_finger == -1:
				look_finger = event.index
				last_touch = event.position
		else:
			if event.index == move_finger:
				move_finger = -1
				move_input = Vector2.ZERO
			if event.index == look_finger:
				look_finger = -1
	elif event is InputEventScreenDrag:
		if event.index == move_finger:
			var drag_delta: Vector2 = event.position - move_origin
			move_input = Vector2(clampf(drag_delta.x / 65.0, -1.0, 1.0), clampf(drag_delta.y / 65.0, -1.0, 1.0))
		elif event.index == look_finger:
			_rotate_view(event.relative * touch_sensitivity)

func _rotate_view(delta: Vector2) -> void:
	rotate_y(-delta.x)
	pitch = clampf(pitch - delta.y, deg_to_rad(-78), deg_to_rad(78))
	camera.rotation.x = pitch

func _physics_process(delta: float) -> void:
	fire_cooldown = maxf(0.0, fire_cooldown - delta)
	var input_vec := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): input_vec.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): input_vec.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): input_vec.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): input_vec.x += 1.0
	if move_input.length() > 0.08:
		input_vec = move_input
	input_vec = input_vec.limit_length(1.0)
	var direction := (global_transform.basis * Vector3(input_vec.x, 0, input_vec.y)).normalized()
	var sprint := Input.is_key_pressed(KEY_SHIFT) or (game != null and game.is_running_touch())
	var speed := run_speed if sprint else walk_speed
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = -0.2
	move_and_slide()

	if Input.is_key_pressed(KEY_SPACE) and is_on_floor():
		velocity.y = 5.0

	if game != null and game.consume_fire():
		_fire()
	if game != null and game.consume_use():
		_use()
	if Input.is_key_pressed(KEY_E):
		pass
	if game != null:
		game.update_status(health, ammo)

	var bob := sin(Time.get_ticks_msec() * 0.012) * 0.012 * (1.0 if input_vec.length() > 0.1 else 0.2)
	camera.position.y = 1.55 + bob
	weapon.position.y = -0.25 + bob * 1.5

func _fire() -> void:
	if fire_cooldown > 0.0:
		return
	if ammo <= 0:
		if game != null: game.say("Пустой магазин. Нажми R или ЗАРЯД.")
		return
	ammo -= 1
	fire_cooldown = 0.25
	shot_flash = 0.06
	weapon.position.z = -0.42
	if game != null:
		game.try_shoot(camera.global_position, -camera.global_transform.basis.z)
		game.update_status(health, ammo)

func _use() -> void:
	if game != null:
		game.try_pickup(global_position)

func reload_weapon() -> void:
	ammo = magazine_size
	if game != null:
		game.say("Магазин перезаряжен.")
		game.update_status(health, ammo)
