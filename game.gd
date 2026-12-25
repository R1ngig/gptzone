extends Node3D

const PLAYER_SCRIPT = preload("res://scripts/player.gd")

var player: CharacterBody3D
var status_label: Label
var message_label: Label
var artifact_taken := false
var enemy: Node3D
var artifact: Node3D
var fire_button: Button
var use_button: Button
var run_button: Button
var joy_center := Vector2.ZERO
var joy_vector := Vector2.ZERO
var joy_touch := -1
var look_touch := -1
var last_look := Vector2.ZERO
var fire_requested := false
var use_requested := false
var running_touch := false

func _ready() -> void:
	_build_world()
	_build_ui()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _build_world() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.12, 0.18, 0.18)
	sky_mat.sky_horizon_color = Color(0.48, 0.53, 0.48)
	sky_mat.ground_bottom_color = Color(0.12, 0.15, 0.13)
	sky_mat.ground_horizon_color = Color(0.34, 0.38, 0.32)
	env.sky.sky_material = sky_mat
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.52, 0.57, 0.49)
	env.ambient_light_energy = 0.65
	env.fog_enabled = true
	env.fog_light_color = Color(0.42, 0.48, 0.42)
	env.fog_density = 0.012
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -32, 0)
	sun.light_energy = 0.8
	sun.shadow_enabled = true
	add_child(sun)

	_make_box("Ground", Vector3(0, -0.5, -22), Vector3(70, 1, 100), Color(0.22, 0.26, 0.20))
	_make_box("Road", Vector3(0, 0.02, -20), Vector3(5, 0.08, 75), Color(0.26, 0.27, 0.23))

	# Ruined roadside buildings
	_make_box("Ruined building", Vector3(-9, 2, -15), Vector3(9, 4, 9), Color(0.34, 0.33, 0.28))
	_make_box("Roof", Vector3(-9, 4.1, -15), Vector3(9.4, 0.35, 9.4), Color(0.20, 0.23, 0.20))
	_make_box("Door opening shadow", Vector3(-4.42, 1.0, -12.0), Vector3(0.08, 2.0, 1.5), Color(0.08, 0.10, 0.09))
	_make_box("Distant building", Vector3(10, 1.8, -30), Vector3(10, 3.6, 8), Color(0.30, 0.31, 0.27))
	_make_box("Distant roof", Vector3(10, 3.8, -30), Vector3(10.4, 0.3, 8.4), Color(0.18, 0.21, 0.18))

	# Trees: trunks and irregular low-poly crowns
	for i in range(34):
		var x := sin(float(i) * 17.31) * 22.0
		var z := -5.0 - float(i) * 2.0
		if absf(x) < 4.5:
			x += signf(x) * 5.5 if x != 0.0 else 6.0
		var trunk_h := 2.8 + float(i % 4) * 0.35
		_make_cylinder("Tree trunk", Vector3(x, trunk_h * 0.5, z), 0.22, trunk_h, Color(0.24, 0.20, 0.14))
		_make_sphere("Tree crown", Vector3(x, trunk_h + 0.65, z), Vector3(1.1, 1.35, 1.1), Color(0.16, 0.23 + float(i % 3) * 0.025, 0.16))

	# Wrecked car
	_make_box("Wrecked car body", Vector3(4.5, 0.65, -18), Vector3(2.5, 0.9, 4.2), Color(0.20, 0.25, 0.24))
	_make_box("Car cabin", Vector3(4.5, 1.35, -18.2), Vector3(1.8, 0.65, 2.0), Color(0.13, 0.18, 0.17))
	for wx in [3.3, 5.7]:
		for wz in [-19.2, -16.8]:
			_make_cylinder("Wheel", Vector3(wx, 0.35, wz), 0.42, 0.25, Color(0.06, 0.07, 0.06), Vector3(0, 0, 90))

	# Anomaly marker and artifact pickup
	var anomaly := _make_sphere("Anomaly", Vector3(1.0, 0.55, -11.0), Vector3(0.8, 0.8, 0.8), Color(0.35, 0.72, 0.48, 0.72))
	anomaly.transparency = 0.25
	var glow := OmniLight3D.new()
	glow.position = Vector3(1.0, 1.1, -11.0)
	glow.light_color = Color(0.35, 0.9, 0.55)
	glow.light_energy = 1.8
	glow.omni_range = 5.0
	add_child(glow)
	artifact = _make_sphere("Medusa artifact", Vector3(2.2, 0.65, -12.5), Vector3(0.28, 0.42, 0.28), Color(0.75, 0.85, 0.58))
	artifact.position.y = 0.8

	# Mutant
	enemy = Node3D.new()
	enemy.name = "Mutant"
	add_child(enemy)
	_add_sphere_to(enemy, Vector3(0, 0.8, 0), Vector3(0.52, 0.72, 0.42), Color(0.25, 0.29, 0.22))
	_add_sphere_to(enemy, Vector3(0, 1.55, -0.02), Vector3(0.4, 0.4, 0.38), Color(0.31, 0.34, 0.25))
	_add_sphere_to(enemy, Vector3(-0.17, 1.62, -0.36), Vector3(0.07, 0.07, 0.05), Color(0.9, 0.12, 0.06))
	_add_sphere_to(enemy, Vector3(0.17, 1.62, -0.36), Vector3(0.07, 0.07, 0.05), Color(0.9, 0.12, 0.06))
	enemy.position = Vector3(2, 0, -20)

	player = CharacterBody3D.new()
	player.name = "Player"
	player.set_script(PLAYER_SCRIPT)
	add_child(player)
	player.position = Vector3(0, 0.1, 3.5)
	player.set("game", self)

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)

	status_label = Label.new()
	status_label.position = Vector2(18, 16)
	status_label.add_theme_font_size_override("font_size", 20)
	status_label.add_theme_color_override("font_color", Color(0.92, 0.93, 0.83))
	status_label.text = "ЗОНА · СЕКТОР 04\nЗдоровье: 100   Патроны: 12\nАртефакт: нет"
	root.add_child(status_label)

	message_label = Label.new()
	message_label.anchor_left = 0.5
	message_label.anchor_right = 0.5
	message_label.offset_left = -230
	message_label.offset_right = 230
	message_label.offset_top = 72
	message_label.offset_bottom = 120
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.add_theme_font_size_override("font_size", 18)
	message_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.76))
	message_label.text = "Найди артефакт у старой остановки"
	root.add_child(message_label)

	var joy := Control.new()
	joy.name = "JoystickArea"
	joy.position = Vector2(28, -178)
	joy.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joy.custom_minimum_size = Vector2(150, 150)
	root.add_child(joy)
	var ring := ColorRect.new()
	ring.size = Vector2(138, 138)
	ring.position = Vector2(6, 6)
	ring.color = Color(0.12, 0.18, 0.14, 0.42)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy.add_child(ring)
	var ring_style := StyleBoxFlat.new()
	ring_style.bg_color = Color(0.12, 0.18, 0.14, 0.25)
	ring_style.border_color = Color(0.8, 0.85, 0.75, 0.6)
	ring_style.set_border_width_all(2)
	ring_style.set_corner_radius_all(70)
	ring.add_theme_stylebox_override("panel", ring_style)
	# Joystick input is read by the player script using screen touch events.

	var buttons := HBoxContainer.new()
	buttons.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	buttons.position = Vector2(-310, -150)
	buttons.add_theme_constant_override("separation", 10)
	root.add_child(buttons)
	fire_button = _make_button("ОГОНЬ", buttons)
	use_button = _make_button("ВЗЯТЬ", buttons)
	run_button = _make_button("БЕГ", buttons)
	var reload_button := _make_button("ЗАРЯД", buttons)
	fire_button.button_down.connect(func(): fire_requested = true)
	use_button.button_down.connect(func(): use_requested = true)
	run_button.button_down.connect(func(): running_touch = true)
	run_button.button_up.connect(func(): running_touch = false)
	reload_button.pressed.connect(func(): player.reload_weapon())

func _make_button(label_text: String, parent: Control) -> Button:
	var b := Button.new()
	b.text = label_text
	b.custom_minimum_size = Vector2(68, 62)
	b.add_theme_font_size_override("font_size", 15)
	parent.add_child(b)
	return b

func consume_fire() -> bool:
	if fire_requested:
		fire_requested = false
		return true
	return false

func consume_use() -> bool:
	if use_requested:
		use_requested = false
		return true
	return false

func is_running_touch() -> bool:
	return running_touch

func get_joystick() -> Vector2:
	return joy_vector

func update_status(hp: int, ammo: int) -> void:
	status_label.text = "ЗОНА · СЕКТОР 04\nЗдоровье: %d   Патроны: %d\nАртефакт: %s" % [hp, ammo, "Медуза" if artifact_taken else "нет"]

func say(text: String) -> void:
	message_label.text = text

func try_pickup(world_pos: Vector3) -> void:
	if not artifact_taken and world_pos.distance_to(artifact.global_position) < 3.0:
		artifact_taken = true
		artifact.queue_free()
		say("Артефакт «Медуза» найден! Возвращайся к началу локации.")
	elif artifact_taken and world_pos.distance_to(Vector3(0, 0, 3.5)) < 3.5:
		say("Сидорович: неплохо. Задание выполнено!")
	else:
		say("Поблизости ничего полезного нет.")

func try_shoot(from: Vector3, direction: Vector3) -> void:
	if is_instance_valid(enemy) and enemy.position.distance_to(from) < 14.0:
		var to_enemy := (enemy.global_position + Vector3.UP * 1.0 - from).normalized()
		if direction.dot(to_enemy) > 0.94:
			enemy.queue_free()
			enemy = null
			say("Мутант повержен.")

func _make_box(label: String, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.position = pos
	_set_material(node, color)
	add_child(node)
	var body := StaticBody3D.new()
	body.position = pos
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	shape.shape = box_shape
	body.add_child(shape)
	add_child(body)
	return node

func _make_sphere(label: String, pos: Vector3, scale_value: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 12
	mesh.rings = 8
	node.mesh = mesh
	node.position = pos
	node.scale = scale_value
	_set_material(node, color)
	add_child(node)
	return node

func _make_cylinder(label: String, pos: Vector3, radius: float, height: float, color: Color, rotation_deg := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 8
	node.mesh = mesh
	node.position = pos
	node.rotation_degrees = rotation_deg
	_set_material(node, color)
	add_child(node)
	return node

func _add_sphere_to(parent: Node3D, pos: Vector3, scale_value: Vector3, color: Color) -> void:
	var node := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radial_segments = 10
	mesh.rings = 8
	node.mesh = mesh
	node.position = pos
	node.scale = scale_value
	_set_material(node, color)
	parent.add_child(node)

func _set_material(node: MeshInstance3D, color: Color) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.92
	node.material_override = mat
