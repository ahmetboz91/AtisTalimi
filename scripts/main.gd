extends Node3D

const WEAPONS := [
	{"name":"MP5", "kind":"HAFIF MAKINELI", "mag":30, "rpm":800, "reload":1.5},
	{"name":"G3", "kind":"Piyade tufegi", "mag":20, "rpm":500, "reload":2.0},
	{"name":"MG3", "kind":"Genel maksat makineli", "mag":50, "rpm":1000, "reload":2.8},
	{"name":"Minigun", "kind":"Doner namlulu", "mag":100, "rpm":3000, "reload":3.2},
	{"name":"AK-47", "kind":"Piyade tufegi", "mag":30, "rpm":600, "reload":1.8},
	{"name":"M4A1", "kind":"Piyade tufegi", "mag":30, "rpm":800, "reload":1.6},
	{"name":"M16", "kind":"Piyade tufegi", "mag":30, "rpm":750, "reload":1.7},
	{"name":"AUG", "kind":"Bullpup tufek", "mag":30, "rpm":700, "reload":1.7},
	{"name":"SCAR-H", "kind":"Muharebe tufegi", "mag":20, "rpm":600, "reload":2.0},
	{"name":"UMP45", "kind":"HAFIF MAKINELI", "mag":25, "rpm":600, "reload":1.7},
	{"name":"Glock 17", "kind":"Tabanca", "mag":17, "rpm":400, "reload":1.3},
	{"name":"Desert Eagle", "kind":"Buyuk kalibre tabanca", "mag":7, "rpm":250, "reload":1.8},
	{"name":"Remington 870", "kind":"Pompalı tufek", "mag":8, "rpm":70, "reload":2.0},
	{"name":"Barrett M82", "kind":"Keskin nisanci tufegi", "mag":10, "rpm":40, "reload":2.5}
]

var camera: Camera3D
var target_root: Node3D
var weapon_index := 0
var ammo := 30
var reserve := 9999
var shots := 0
var hits := 0
var is_reloading := false
var in_range := false
var splash_done := false
var look_touch := -1
var last_touch := Vector2.ZERO
var fire_timer := 0.0
var reload_timer: Timer
var splash_timer: Timer
var ui_layer: CanvasLayer
var splash_panel: Control
var menu_panel: Control
var hud: Control
var weapon_label: Label
var ammo_label: Label
var stats_label: Label
var status_label: Label
var weapon_select: OptionButton
var fire_button: Button
var reload_button: Button
var audio_player: AudioStreamPlayer
var weapon_mesh: MeshInstance3D
var muzzle_flash: OmniLight3D
var recoil := 0.0

func _ready() -> void:
	_build_world()
	_build_ui()
	_build_audio()
	_select_weapon(0)
	_show_splash()
	set_process(true)
	set_process_input(true)

func _process(delta: float) -> void:
	if recoil > 0.0:
		recoil = move_toward(recoil, 0.0, delta * 5.0)
		if camera:
			camera.position.y = 1.65 - recoil * 0.035
	if fire_timer > 0.0:
		fire_timer -= delta
	if muzzle_flash and muzzle_flash.visible:
		muzzle_flash.visible = false

func _build_world() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.48, 0.52)
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -25, 0)
	sun.light_energy = 1.15
	add_child(sun)

	var floor_body := StaticBody3D.new()
	var floor_mesh := MeshInstance3D.new()
	var floor := PlaneMesh.new()
	floor.size = Vector2(50, 70)
	floor_mesh.mesh = floor
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.19, 0.22, 0.21)
	floor_mat.roughness = 0.95
	floor_mesh.material_override = floor_mat
	floor_body.add_child(floor_mesh)
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(50, 0.2, 70)
	floor_shape.shape = box
	floor_shape.position.y = -0.1
	floor_body.add_child(floor_shape)
	add_child(floor_body)

	_add_wall(Vector3(0, 3, -24), Vector3(50, 6, 0.5))
	_add_wall(Vector3(-25, 3, 0), Vector3(0.5, 6, 50))
	_add_wall(Vector3(25, 3, 0), Vector3(0.5, 6, 50))

	camera = Camera3D.new()
	camera.position = Vector3(0, 1.65, 8)
	camera.rotation_degrees = Vector3(0, 0, 0)
	camera.current = true
	add_child(camera)

	target_root = Node3D.new()
	target_root.name = "Targets"
	add_child(target_root)
	for i in range(5):
		_add_target(Vector3(-8.0 + i * 4.0, 1.5, -15.0 - (i % 2) * 2.0))

	_build_weapon_view()

func _add_wall(pos: Vector3, size: Vector3) -> void:
	var wall := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	wall.mesh = mesh
	wall.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.16, 0.17)
	mat.roughness = 0.9
	wall.material_override = mat
	add_child(wall)

func _add_target(pos: Vector3) -> void:
	var target := Node3D.new()
	target.position = pos
	target.set_script(load("res://scripts/target.gd"))
	target_root.add_child(target)

func _build_weapon_view() -> void:
	weapon_mesh = MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.22, 0.18, 0.85)
	weapon_mesh.mesh = mesh
	weapon_mesh.position = Vector3(0.34, -0.28, -0.72)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.055, 0.065, 0.065)
	mat.metallic = 0.72
	mat.roughness = 0.38
	weapon_mesh.material_override = mat
	camera.add_child(weapon_mesh)

	var barrel := MeshInstance3D.new()
	var barrel_mesh := CylinderMesh.new()
	barrel_mesh.top_radius = 0.035
	barrel_mesh.bottom_radius = 0.035
	barrel_mesh.height = 0.55
	barrel.mesh = barrel_mesh
	barrel.rotation_degrees.x = 90
	barrel.position = Vector3(0.34, -0.23, -1.18)
	barrel.material_override = mat
	camera.add_child(barrel)

	muzzle_flash = OmniLight3D.new()
	muzzle_flash.light_color = Color(1.0, 0.55, 0.15)
	muzzle_flash.light_energy = 2.5
	muzzle_flash.omni_range = 3.0
	muzzle_flash.position = Vector3(0.34, -0.23, -1.48)
	muzzle_flash.visible = false
	camera.add_child(muzzle_flash)

func _build_ui() -> void:
	ui_layer = CanvasLayer.new()
	add_child(ui_layer)
	splash_panel = Control.new()
	splash_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_layer.add_child(splash_panel)
	var splash_bg := ColorRect.new()
	splash_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	splash_bg.color = Color(0.015, 0.025, 0.03)
	splash_panel.add_child(splash_bg)
	var splash_title := _label("ATIS TALIMI", 54, Color(0.0, 0.85, 0.9))
	splash_title.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	splash_title.position = Vector2(-250, -45)
	splash_title.size = Vector2(500, 90)
	splash_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	splash_panel.add_child(splash_title)
	var splash_sub := _label("FPS POLIGON SIMULATOR", 18, Color(0.65, 0.78, 0.8))
	splash_sub.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	splash_sub.position = Vector2(-220, 38)
	splash_sub.size = Vector2(440, 35)
	splash_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	splash_panel.add_child(splash_sub)

	menu_panel = Control.new()
	menu_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_layer.add_child(menu_panel)
	var menu_bg := ColorRect.new()
	menu_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_bg.color = Color(0.015, 0.025, 0.03, 0.93)
	menu_panel.add_child(menu_bg)
	var title := _label("ATIS TALIMI", 44, Color(0.0, 0.85, 0.9))
	title.position = Vector2(55, 40)
	title.size = Vector2(600, 65)
	menu_panel.add_child(title)
	var subtitle := _label("SILAHINI SEC  •  POLIGONA GIR  •  ATIŞA BASLA", 17, Color(0.72, 0.8, 0.81))
	subtitle.position = Vector2(58, 112)
	subtitle.size = Vector2(700, 35)
	menu_panel.add_child(subtitle)

	weapon_select = OptionButton.new()
	weapon_select.position = Vector2(60, 190)
	weapon_select.size = Vector2(420, 58)
	weapon_select.add_theme_font_size_override("font_size", 22)
	for w in WEAPONS:
		weapon_select.add_item(w.name)
	weapon_select.item_selected.connect(_select_weapon)
	menu_panel.add_child(weapon_select)

	var start := _button("POLIGONA GIR", Vector2(60, 275), Vector2(300, 65))
	start.pressed.connect(_start_range)
	menu_panel.add_child(start)
	var hint := _label("Mobil: Ekrana dokunarak cevreye bak. ATES butonuyla atis yap.\nSarjor bosalinca otomatik doldurulur.", 17, Color(0.68, 0.75, 0.76))
	hint.position = Vector2(60, 370)
	hint.size = Vector2(650, 80)
	menu_panel.add_child(hint)

	hud = Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_layer.add_child(hud)
	var top_bar := ColorRect.new()
	top_bar.position = Vector2(0, 0)
	top_bar.size = Vector2(1280, 70)
	top_bar.color = Color(0.01, 0.02, 0.025, 0.72)
	hud.add_child(top_bar)
	weapon_label = _label("MP5", 24, Color(0.0, 0.88, 0.92))
	weapon_label.position = Vector2(28, 15)
	weapon_label.size = Vector2(300, 40)
	hud.add_child(weapon_label)
	ammo_label = _label("30 / ∞", 26, Color.WHITE)
	ammo_label.position = Vector2(970, 12)
	ammo_label.size = Vector2(270, 45)
	ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud.add_child(ammo_label)
	stats_label = _label("ATIS: 0    ISABET: 0", 18, Color(0.85, 0.9, 0.9))
	stats_label.position = Vector2(28, 82)
	stats_label.size = Vector2(400, 35)
	hud.add_child(stats_label)
	status_label = _label("HAZIR", 18, Color(0.0, 0.9, 0.7))
	status_label.position = Vector2(28, 120)
	status_label.size = Vector2(350, 35)
	hud.add_child(status_label)

	var crosshair := _label("+", 34, Color(0.0, 1.0, 0.9))
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	crosshair.position = Vector2(-18, -25)
	crosshair.size = Vector2(36, 50)
	crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(crosshair)

	fire_button = _button("ATES", Vector2(1080, 545), Vector2(155, 115))
	fire_button.add_theme_font_size_override("font_size", 27)
	fire_button.button_down.connect(_fire)
	hud.add_child(fire_button)
	reload_button = _button("SARJOR", Vector2(910, 585), Vector2(145, 65))
	reload_button.pressed.connect(_reload)
	hud.add_child(reload_button)
	var back := _button("MENU", Vector2(28, 620), Vector2(120, 55))
	back.pressed.connect(_back_to_menu)
	hud.add_child(back)

	reload_timer = Timer.new()
	reload_timer.one_shot = true
	reload_timer.timeout.connect(_finish_reload)
	add_child(reload_timer)
	splash_timer = Timer.new()
	splash_timer.one_shot = true
	splash_timer.wait_time = 3.0
	splash_timer.timeout.connect(_finish_splash)
	add_child(splash_timer)

	menu_panel.visible = false
	hud.visible = false

func _label(text_value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func _button(text_value: String, pos: Vector2, size_value: Vector2) -> Button:
	var b := Button.new()
	b.text = text_value
	b.position = pos
	b.size = size_value
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_color_override("font_color", Color(0.0, 0.9, 0.92))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.09, 0.1, 0.95)
	style.border_color = Color(0.0, 0.65, 0.7)
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	b.add_theme_stylebox_override("normal", style)
	return b

func _build_audio() -> void:
	audio_player = AudioStreamPlayer.new()
	audio_player.volume_db = -8.0
	add_child(audio_player)

func _show_splash() -> void:
	splash_panel.visible = true
	menu_panel.visible = false
	hud.visible = false
	_play_prototype_shot()
	splash_timer.start(3.0)

func _finish_splash() -> void:
	splash_panel.visible = false
	menu_panel.visible = true
	splash_done = true

func _select_weapon(index: int) -> void:
	weapon_index = clampi(index, 0, WEAPONS.size() - 1)
	ammo = WEAPONS[weapon_index].mag
	_update_hud()
	if weapon_label:
		weapon_label.text = WEAPONS[weapon_index].name + "  •  " + WEAPONS[weapon_index].kind

func _start_range() -> void:
	in_range = true
	menu_panel.visible = false
	hud.visible = true
	_update_hud()
	status_label.text = "POLIGON HAZIR"

func _back_to_menu() -> void:
	in_range = false
	hud.visible = false
	menu_panel.visible = true

func _fire() -> void:
	if not in_range or is_reloading or fire_timer > 0.0:
		return
	if ammo <= 0:
		_reload()
		return
	ammo -= 1
	shots += 1
	recoil = minf(recoil + 0.7, 1.6)
	if muzzle_flash:
		muzzle_flash.visible = true
	_play_prototype_shot()
	var from := camera.global_position
	var to := from + (-camera.global_transform.basis.z * 100.0)
	var query := PhysicsRayQueryParameters3D.create(from, to)
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	if not result.is_empty():
		var collider = result.get("collider")
		if collider and collider.has_method("register_hit"):
			collider.register_hit()
			hits += 1
			status_label.text = "ISABET!"
			status_label.add_theme_color_override("font_color", Color(0.1, 1.0, 0.55))
		else:
			status_label.text = "HEDEF DISI"
			status_label.add_theme_color_override("font_color", Color(1.0, 0.75, 0.25))
	fire_timer = 60.0 / float(WEAPONS[weapon_index].rpm)
	_update_hud()
	if ammo == 0:
		_reload()

func _reload() -> void:
	if is_reloading or ammo == WEAPONS[weapon_index].mag:
		return
	is_reloading = true
	status_label.text = "SARJOR DEGISTIRILIYOR..."
	status_label.add_theme_color_override("font_color", Color(1.0, 0.75, 0.2))
	reload_timer.start(float(WEAPONS[weapon_index].reload))

func _finish_reload() -> void:
	ammo = WEAPONS[weapon_index].mag
	is_reloading = false
	status_label.text = "HAZIR"
	status_label.add_theme_color_override("font_color", Color(0.0, 0.9, 0.7))
	_update_hud()

func _update_hud() -> void:
	if ammo_label:
		ammo_label.text = str(ammo) + " / ∞"
	if stats_label:
		stats_label.text = "ATIS: " + str(shots) + "    ISABET: " + str(hits)

func _play_prototype_shot() -> void:
	# Gecici, sentezlenmis prototip efekti. Lisansli silah kayitlari daha sonra eklenecek.
	var rate := 22050
	var count := 3300
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in range(count):
		var t := float(i) / float(count)
		var envelope := exp(-t * 22.0) * (1.0 - t)
		var low := sin(float(i) * 0.075) * 0.32
		var noise := randf_range(-1.0, 1.0) * 0.72
		var sample := clampf((low + noise) * envelope, -1.0, 1.0)
		var value := int(sample * 32767.0)
		bytes.encode_s16(i * 2, value)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.data = bytes
	audio_player.stream = stream
	audio_player.play()

func _input(event: InputEvent) -> void:
	if not in_range:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			look_touch = event.index
			last_touch = event.position
		elif event.index == look_touch:
			look_touch = -1
	elif event is InputEventScreenDrag and event.index == look_touch:
		var drag_delta: Vector2 = event.position - last_touch
		last_touch = event.position
		camera.rotate_y(-drag_delta.x * 0.003)
		camera.rotation.x = clampf(camera.rotation.x - drag_delta.y * 0.003, deg_to_rad(-65), deg_to_rad(65))
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		camera.rotate_y(-event.relative.x * 0.003)
		camera.rotation.x = clampf(camera.rotation.x - event.relative.y * 0.003, deg_to_rad(-65), deg_to_rad(65))
	elif event is InputEventKey and event.pressed and event.keycode == KEY_SPACE:
		_fire()
