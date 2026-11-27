extends Node3D

const WEAPONS := [
	{"name":"MP5", "kind":"HAFIF MAKINELI", "mag":30, "rpm":800, "reload":1.5},
	{"name":"G3", "kind":"PIYADE TUFEGI", "mag":20, "rpm":500, "reload":2.0},
	{"name":"MG3", "kind":"GENEL MAKSAT MAKINELI", "mag":50, "rpm":1000, "reload":2.8},
	{"name":"Minigun", "kind":"DONER NAMLULU", "mag":100, "rpm":3000, "reload":3.2},
	{"name":"AK-47", "kind":"PIYADE TUFEGI", "mag":30, "rpm":600, "reload":1.8},
	{"name":"M4A1", "kind":"PIYADE TUFEGI", "mag":30, "rpm":800, "reload":1.6},
	{"name":"M16", "kind":"PIYADE TUFEGI", "mag":30, "rpm":750, "reload":1.7},
	{"name":"AUG", "kind":"BULLPUP TUFEK", "mag":30, "rpm":700, "reload":1.7},
	{"name":"SCAR-H", "kind":"MUHAREBE TUFEGI", "mag":20, "rpm":600, "reload":2.0},
	{"name":"UMP45", "kind":"HAFIF MAKINELI", "mag":25, "rpm":600, "reload":1.7},
	{"name":"Glock 17", "kind":"TABANCA", "mag":17, "rpm":400, "reload":1.3},
	{"name":"Desert Eagle", "kind":"BUYUK KALIBRE TABANCA", "mag":7, "rpm":250, "reload":1.8},
	{"name":"Remington 870", "kind":"POMPALI TUFEK", "mag":8, "rpm":70, "reload":2.0},
	{"name":"Barrett M82", "kind":"KESKIN NISANCI TUFEGI", "mag":10, "rpm":40, "reload":2.5}
]
const ENVIRONMENTS := ["KAPALI POLIGON", "ACIK ARAZI", "ORMAN EGITIM ALANI"]
const MODES := ["SERBEST ANTRENMAN", "60 SANIYE", "30 MERMI", "HAREKETLI HEDEFLER", "KESKIN NISANCI", "TEPKI ANTRENMANI"]

var camera: Camera3D
var target_root: Node3D
var scenery_root: Node3D
var world_environment: WorldEnvironment
var floor_material: StandardMaterial3D
var sun_light: DirectionalLight3D
var weapon_root: Node3D
var muzzle_flash: OmniLight3D
var audio_player: AudioStreamPlayer
var prototype_shot_stream: AudioStreamWAV
var settings_config := ConfigFile.new()
var volume_db := -8.0
var reload_timer: Timer
var splash_timer: Timer

var ui_layer: CanvasLayer
var splash_panel: Control
var menu_panel: Control
var hud: Control
var result_panel: Control
var settings_panel: Control
var records_panel: Control
var weapon_select: OptionButton
var environment_select: OptionButton
var mode_select: OptionButton
var weapon_label: Label
var ammo_label: Label
var stats_label: Label
var status_label: Label
var timer_label: Label
var result_label: Label
var sensitivity_slider: HSlider
var volume_slider: HSlider
var ads_button: Button
var fire_button: Button
var reload_button: Button

var weapon_index := 0
var environment_index := 0
var mode_index := 0
var ammo := 30
var shots := 0
var hits := 0
var misses := 0
var score := 0
var reserve := 9999
var elapsed := 0.0
var session_active := false
var is_reloading := false
var trigger_held := false
var aiming := false
var recoil := 0.0
var fire_timer := 0.0
var look_touch := -1
var last_touch := Vector2.ZERO
var sensitivity := 0.003
var move_forward := false
var move_backward := false
var move_left := false
var move_right := false
var move_speed := 4.2
var splash_finished := false
var joystick_vector := Vector2.ZERO
var sprinting := false
var crouching := false
var best_score := 0
var best_accuracy := 0.0
var completed_sessions := 0
var total_shots := 0
var total_hits := 0

func _ready() -> void:
	_load_settings()
	_build_ui()
	_build_audio()
	_show_splash()
	call_deferred("_initialize_world")
	set_process(true)
	set_process_input(true)

func _initialize_world() -> void:
	_build_world()
	_select_weapon(weapon_index)

func _process(delta: float) -> void:
	if session_active:
		elapsed += delta
		if mode_index == 1 and elapsed >= 60.0:
			_finish_session("SURE TAMAMLANDI")
		elif mode_index == 2 and shots >= 30:
			_finish_session("30 MERMI TAMAMLANDI")
		elif mode_index == 4 and shots >= 10:
			_finish_session("10 ATIŞLIK HASSASIYET TESTI")
		elif mode_index == 5 and elapsed >= 30.0:
			_finish_session("30 SANIYELIK TEPKI TESTI")
		_update_timer()
		_move_player(delta)
	if recoil > 0.0:
		recoil = move_toward(recoil, 0.0, delta * 5.0)
	if camera:
		camera.position.y = (1.0 if crouching else 1.65) - recoil * 0.035
		camera.fov = lerpf(camera.fov, 52.0 if aiming else 75.0, delta * 8.0)
	if fire_timer > 0.0:
		fire_timer -= delta
	elif trigger_held and session_active and not is_reloading:
		_fire()
	if muzzle_flash and muzzle_flash.visible:
		muzzle_flash.visible = false
	if weapon_root:
		var p := Vector3(0.34, -0.28, -0.72)
		if aiming:
			p = Vector3(0.0, -0.19, -0.52)
		if is_reloading:
			p += Vector3(0.0, -0.18, 0.12)
			weapon_root.rotation.z = lerpf(weapon_root.rotation.z, -0.38, delta * 5.0)
		else:
			weapon_root.rotation.z = lerpf(weapon_root.rotation.z, 0.0, delta * 8.0)
		weapon_root.position = weapon_root.position.lerp(p + Vector3(0, -recoil * 0.035, recoil * 0.06), delta * 12.0)
		weapon_root.scale = weapon_root.scale.lerp(Vector3.ONE * (0.88 if aiming else 1.0), delta * 10.0)

func _move_player(delta: float) -> void:
	var d := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP) or move_forward: d.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN) or move_backward: d.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT) or move_left: d.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT) or move_right: d.x += 1.0
	d += joystick_vector
	if d.length_squared() > 1.0: d = d.normalized()
	if d.length_squared() > 0.0 and camera:
		d = d.normalized()
		var f := -camera.global_transform.basis.z
		var r := camera.global_transform.basis.x
		var current_speed := move_speed * (1.55 if sprinting else 1.0) * (0.58 if crouching else 1.0)
		var travel := (r * d.x + f * -d.y) * current_speed * delta
		camera.position.x = clampf(camera.position.x + travel.x, -21.0, 21.0)
		camera.position.z = clampf(camera.position.z + travel.z, -22.0, 8.0)

func _build_world() -> void:
	world_environment = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.035, 0.055, 0.065)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.66, 0.68)
	env.ambient_light_energy = 0.85
	world_environment.environment = env
	add_child(world_environment)

	sun_light = DirectionalLight3D.new()
	sun_light.rotation_degrees = Vector3(-48, -25, 0)
	sun_light.light_energy = 0.8
	add_child(sun_light)

	floor_material = StandardMaterial3D.new()
	floor_material.albedo_color = Color(0.16, 0.19, 0.2)
	floor_material.roughness = 1.0
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(54, 70)
	floor_mesh.mesh = plane
	floor_mesh.material_override = floor_material
	floor_mesh.position = Vector3(0, -0.12, -8)
	add_child(floor_mesh)

	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(54, 0.25, 70)
	floor_shape.shape = box
	floor_shape.position = Vector3(0, -0.12, -8)
	floor_body.add_child(floor_shape)
	add_child(floor_body)

	camera = Camera3D.new()
	camera.position = Vector3(0, 1.65, 8)
	camera.current = true
	camera.fov = 75.0
	add_child(camera)

	scenery_root = Node3D.new()
	add_child(scenery_root)
	target_root = Node3D.new()
	add_child(target_root)
	_build_weapon_view()
	_apply_environment(environment_index)
	_spawn_targets()

func _apply_environment(index: int) -> void:
	environment_index = clampi(index, 0, 2)
	if not world_environment or not floor_material: return
	var env := world_environment.environment
	for child in scenery_root.get_children():
		child.queue_free()
	match environment_index:
		0:
			env.background_color = Color(0.025, 0.035, 0.042)
			floor_material.albedo_color = Color(0.11, 0.13, 0.14)
			sun_light.light_energy = 0.5
			_load_detailed_range()
		1:
			env.background_color = Color(0.38, 0.58, 0.76)
			floor_material.albedo_color = Color(0.36, 0.31, 0.22)
			sun_light.light_energy = 1.15
			for i in range(12):
				_add_box(Vector3(-22 + i * 4, 0.45, -20), Vector3(2.0, 0.9, 1.0), Color(0.36, 0.29, 0.18))
			for cover in range(5):
				_add_box(Vector3(-16.0 + cover * 8.0, 0.85, -7.0 - float(cover % 2) * 7.0), Vector3(2.8, 1.7, 0.45), Color(0.28, 0.31, 0.23))
			_add_box(Vector3(0, 0.5, -27), Vector3(50, 1.0, 0.5), Color(0.42, 0.35, 0.22))
		2:
			env.background_color = Color(0.12, 0.25, 0.18)
			floor_material.albedo_color = Color(0.12, 0.2, 0.11)
			sun_light.light_energy = 0.78
			for i in range(18):
				var x := -24.0 + float(i % 9) * 6.0
				var z := -8.0 - float(i / 9) * 13.0
				_add_tree(Vector3(x, 0, z))
	if environment_select and environment_select.selected != environment_index:
		environment_select.select(environment_index)

func _load_detailed_range() -> void:
	var path := "res://assets/detailed_range.glb"
	if ResourceLoader.exists(path):
		var packed := load(path) as PackedScene
		if packed:
			var range_scene := packed.instantiate() as Node3D
			if range_scene:
				range_scene.name = "DetailedFourLaneRange"
				range_scene.position = Vector3(0, 0, -12)
				scenery_root.add_child(range_scene)
				return
	# Fallback only if the downloaded CC0 scene is unavailable.
	for lane in range(4):
		_add_box(Vector3(-6.0 + lane * 4.0, 2.0, -12), Vector3(0.16, 4.0, 0.16), Color(0.28, 0.32, 0.33))
		_add_box(Vector3(-6.0 + lane * 4.0, 3.9, -12), Vector3(3.8, 0.14, 0.16), Color(0.22, 0.27, 0.28))

func _add_box(pos: Vector3, size: Vector3, color: Color) -> void:
	var m := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	m.mesh = mesh
	m.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.92
	m.material_override = mat
	scenery_root.add_child(m)

func _add_tree(pos: Vector3) -> void:
	var trunk := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.18
	tm.bottom_radius = 0.28
	tm.height = 2.5
	trunk.mesh = tm
	trunk.position = pos + Vector3(0, 1.25, 0)
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color(0.22, 0.15, 0.09)
	trunk.material_override = bark
	scenery_root.add_child(trunk)
	var crown := MeshInstance3D.new()
	var cm := SphereMesh.new()
	cm.radius = 1.35
	cm.height = 2.7
	crown.mesh = cm
	crown.position = pos + Vector3(0, 3.0, 0)
	var leaves := StandardMaterial3D.new()
	leaves.albedo_color = Color(0.08, 0.24, 0.12)
	crown.material_override = leaves
	scenery_root.add_child(crown)

func _spawn_targets() -> void:
	for child in target_root.get_children():
		child.queue_free()
	var count := 6
	for i in range(count):
		var t := Node3D.new()
		t.position = Vector3(-12.5 + float(i) * 5.0, 1.45, -12.0 - float(i % 3) * 5.0)
		t.set_script(load("res://scripts/target.gd"))
		t.set("motion_enabled", mode_index == 3 or mode_index == 5 or i % 2 == 1)
		t.set("target_kind", i % 3)
		target_root.add_child(t)

func _build_weapon_view() -> void:
	weapon_root = Node3D.new()
	weapon_root.position = Vector3(0.34, -0.28, -0.72)
	camera.add_child(weapon_root)
	_rebuild_weapon_model()

func _part(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> void:
	var mesh_node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_node.mesh = mesh
	mesh_node.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.55
	mat.roughness = 0.42
	mesh_node.material_override = mat
	parent.add_child(mesh_node)

func _barrel(parent: Node3D, length: float, radius: float, pos: Vector3) -> void:
	var n := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = length
	n.mesh = m
	n.rotation_degrees.x = 90
	n.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.18, 0.2, 0.2)
	mat.metallic = 0.82
	mat.roughness = 0.28
	n.material_override = mat
	parent.add_child(n)

func _rebuild_weapon_model() -> void:
	if not weapon_root: return
	for child in weapon_root.get_children():
		child.queue_free()
	var n: String = WEAPONS[weapon_index]["name"]
	var receiver := Vector3(0.22, 0.16, 0.48)
	var barrel_len := 0.62
	var mag := Vector3(0.12, 0.29, 0.16)
	if n == "MP5" and ResourceLoader.exists("res://assets/compact_smg.glb"):
		var packed_weapon := load("res://assets/compact_smg.glb") as PackedScene
		if packed_weapon:
			var detailed_weapon := packed_weapon.instantiate() as Node3D
			if detailed_weapon:
				detailed_weapon.name = "DetailedCompactSMG"
                detailed_weapon.position = Vector3.ZERO
                detailed_weapon.rotation_degrees = Vector3.ZERO
                detailed_weapon.scale = Vector3.ONE * 0.72
				weapon_root.add_child(detailed_weapon)
				muzzle_flash = OmniLight3D.new()
				muzzle_flash.light_color = Color(1.0, 0.52, 0.14)
				muzzle_flash.light_energy = 3.0
				muzzle_flash.omni_range = 3.0
				muzzle_flash.position = Vector3(0.0, 0.0, -0.9)
				muzzle_flash.visible = false
				weapon_root.add_child(muzzle_flash)
				return
	if n in ["G3", "Barrett M82"]:
		receiver = Vector3(0.23, 0.18, 0.58)
		mag = Vector3(0.13, 0.32, 0.17)
	elif n == "MG3":
		receiver = Vector3(0.25, 0.19, 0.62)
		barrel_len = 0.78
		mag = Vector3(0.15, 0.16, 0.22)
	elif n == "Minigun":
		receiver = Vector3(0.32, 0.28, 0.48)
		barrel_len = 0.72
		mag = Vector3(0.22, 0.24, 0.25)
	elif n in ["Glock 17", "Desert Eagle"]:
		receiver = Vector3(0.16, 0.13, 0.34)
		barrel_len = 0.36
		mag = Vector3(0.09, 0.22, 0.11)
	elif n == "Remington 870":
		receiver = Vector3(0.19, 0.17, 0.42)
		barrel_len = 0.78
		mag = Vector3(0.12, 0.12, 0.18)
	_part(weapon_root, receiver, Vector3(0, 0, -0.05), Color(0.045, 0.055, 0.06))
	_part(weapon_root, Vector3(0.17, 0.13, 0.25), Vector3(0, -0.13, 0.25), Color(0.075, 0.085, 0.08))
	_part(weapon_root, Vector3(0.13, 0.24, 0.14), Vector3(0, -0.23, 0.03), Color(0.045, 0.055, 0.06))
	_part(weapon_root, mag, Vector3(0, -0.23, -0.12), Color(0.075, 0.085, 0.08))
	_barrel(weapon_root, barrel_len, 0.035, Vector3(0, 0.015, -0.53))
	_part(weapon_root, Vector3(0.24, 0.045, 0.12), Vector3(0, 0.115, -0.03), Color(0.045, 0.055, 0.06))
	if n == "Minigun":
		for i in range(6):
			var a := TAU * float(i) / 6.0
			_barrel(weapon_root, 0.88, 0.022, Vector3(cos(a) * 0.105, sin(a) * 0.105, -0.78))
	else:
		_part(weapon_root, Vector3(0.07, 0.035, 0.09), Vector3(0, 0.13, -0.58), Color(0.045, 0.055, 0.06))
	muzzle_flash = OmniLight3D.new()
	muzzle_flash.light_color = Color(1.0, 0.52, 0.14)
	muzzle_flash.light_energy = 3.0
	muzzle_flash.omni_range = 3.0
	muzzle_flash.position = Vector3(0, 0, -barrel_len - 0.55)
	muzzle_flash.visible = false
	weapon_root.add_child(muzzle_flash)

func _build_ui() -> void:
	ui_layer = CanvasLayer.new()
	add_child(ui_layer)
	splash_panel = _panel(Color(0.012, 0.022, 0.027))
	ui_layer.add_child(splash_panel)
	var st := _label("ATIS TALIMI", 56, Color(0, 0.88, 0.92))
	st.position = Vector2(390, 270)
	st.size = Vector2(500, 80)
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	splash_panel.add_child(st)
	var ss := _label("FPS POLIGON SIMULATOR", 20, Color(0.7, 0.8, 0.82))
	ss.position = Vector2(390, 350)
	ss.size = Vector2(500, 40)
	ss.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	splash_panel.add_child(ss)

	menu_panel = _panel(Color(0.012, 0.022, 0.027, 0.97))
	ui_layer.add_child(menu_panel)
	var title := _label("ATIS TALIMI", 46, Color(0, 0.88, 0.92))
	title.position = Vector2(55, 30)
	title.size = Vector2(600, 65)
	menu_panel.add_child(title)
	var sub := _label("SILAHINI SEC  •  ORTAMINI BELIRLE  •  ANTRENMANA BASLA", 17, Color(0.72, 0.8, 0.81))
	sub.position = Vector2(58, 100)
	sub.size = Vector2(800, 32)
	menu_panel.add_child(sub)

	weapon_select = OptionButton.new()
	weapon_select.position = Vector2(60, 165)
	weapon_select.size = Vector2(390, 52)
	weapon_select.add_theme_font_size_override("font_size", 21)
	for w in WEAPONS: weapon_select.add_item(w["name"])
	weapon_select.item_selected.connect(_select_weapon)
	menu_panel.add_child(weapon_select)

	var el := _label("ORTAM", 17, Color(0, 0.82, 0.86))
	el.position = Vector2(60, 235)
	el.size = Vector2(200, 28)
	menu_panel.add_child(el)
	environment_select = OptionButton.new()
	environment_select.position = Vector2(60, 267)
	environment_select.size = Vector2(390, 48)
	for e in ENVIRONMENTS: environment_select.add_item(e)
	environment_select.item_selected.connect(_apply_environment)
	menu_panel.add_child(environment_select)

	var ml := _label("ANTRENMAN MODU", 17, Color(0, 0.82, 0.86))
	ml.position = Vector2(60, 332)
	ml.size = Vector2(250, 28)
	menu_panel.add_child(ml)
	mode_select = OptionButton.new()
	mode_select.position = Vector2(60, 364)
	mode_select.size = Vector2(390, 48)
	for m in MODES: mode_select.add_item(m)
	mode_select.item_selected.connect(_on_mode_selected)
	menu_panel.add_child(mode_select)

	var start := _button("ANTRENMANA BASLA", Vector2(60, 440), Vector2(390, 64))
	start.pressed.connect(_start_range)
	menu_panel.add_child(start)
	var settings := _button("AYARLAR", Vector2(470, 440), Vector2(190, 64))
	settings.pressed.connect(_show_settings)
	menu_panel.add_child(settings)
	var records := _button("KAYITLARIM", Vector2(470, 520), Vector2(190, 58))
	records.pressed.connect(_show_records)
	menu_panel.add_child(records)
	var info := _label("WASD / YON TUSLARI: HAREKET\nBOS EKRANI SURUKLE: BAKIS\nATES: BASILI TUT  •  SARJOR: OTOMATIK", 17, Color(0.68, 0.76, 0.78))
	info.position = Vector2(470, 165)
	info.size = Vector2(500, 130)
	menu_panel.add_child(info)

	# High-detail G3 artwork in the weapon selection screen.
	var g3_bytes := Marshalls.base64_to_raw(FileAccess.get_file_as_string("res://assets/g3_weapon.webp.b64"))
	var g3_image := Image.new()
	if g3_image.load_webp_from_buffer(g3_bytes) == OK:
		var g3_texture := ImageTexture.create_from_image(g3_image)
		var g3_art := TextureRect.new()
		g3_art.texture = g3_texture
		g3_art.position = Vector2(700, 220)
		g3_art.size = Vector2(520, 260)
		g3_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		g3_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		g3_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		menu_panel.add_child(g3_art)
	var foot := _label("© Ahmet BOZ tarafından YZ ile yaratıldı.", 14, Color(0, 0.55, 0.59))
	foot.position = Vector2(0, 682)
	foot.size = Vector2(1280, 24)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_panel.add_child(foot)

	hud = Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(hud)
	var top := ColorRect.new()
	top.size = Vector2(1280, 66)
	top.color = Color(0.01, 0.02, 0.025, 0.78)
	hud.add_child(top)
	weapon_label = _label("MP5", 22, Color(0, 0.88, 0.92))
	weapon_label.position = Vector2(25, 12)
	weapon_label.size = Vector2(420, 42)
	hud.add_child(weapon_label)
	ammo_label = _label("30 / 9999", 25, Color.WHITE)
	ammo_label.position = Vector2(1000, 10)
	ammo_label.size = Vector2(245, 45)
	ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud.add_child(ammo_label)
	stats_label = _label("ATIS 0   ISABET 0   ORAN %0", 17, Color(0.86, 0.9, 0.9))
	stats_label.position = Vector2(25, 76)
	stats_label.size = Vector2(420, 32)
	hud.add_child(stats_label)
	timer_label = _label("SURE: SERBEST", 17, Color(0, 0.88, 0.78))
	timer_label.position = Vector2(25, 110)
	timer_label.size = Vector2(300, 30)
	hud.add_child(timer_label)
	status_label = _label("HAZIR", 18, Color(0, 0.9, 0.7))
	status_label.position = Vector2(25, 145)
	status_label.size = Vector2(350, 30)
	hud.add_child(status_label)
	var cross := _label("+", 34, Color(0, 1, 0.9))
	cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	cross.position = Vector2(-18, -25)
	cross.size = Vector2(36, 50)
	cross.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(cross)

	var joystick := Control.new()
	joystick.set_script(load("res://scripts/virtual_joystick.gd"))
	joystick.position = Vector2(34, 490)
	joystick.size = Vector2(190, 190)
	joystick.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_KEEP_SIZE)
	joystick.position = Vector2(34, -205)
	joystick.size = Vector2(190, 190)
	joystick.connect("vector_changed", func(v: Vector2): joystick_vector = v)
	hud.add_child(joystick)
	fire_button = _button("ATES", Vector2(1080, 545), Vector2(155, 115))
	fire_button.add_theme_font_size_override("font_size", 27)
	fire_button.button_down.connect(_on_trigger_down)
	fire_button.button_up.connect(_on_trigger_up)
	hud.add_child(fire_button)
	ads_button = _button("NISAN AL", Vector2(900, 500), Vector2(155, 65))
	ads_button.pressed.connect(_toggle_ads)
	hud.add_child(ads_button)
	reload_button = _button("SARJOR", Vector2(910, 585), Vector2(145, 65))
	reload_button.pressed.connect(_reload)
	hud.add_child(reload_button)
	var sprint_button := _button("KOS", Vector2(760, 610), Vector2(105, 52))
	sprint_button.button_down.connect(func(): sprinting = true)
	sprint_button.button_up.connect(func(): sprinting = false)
	hud.add_child(sprint_button)
	var crouch_button := _button("EGIL", Vector2(760, 545), Vector2(105, 52))
	crouch_button.toggle_mode = true
	crouch_button.toggled.connect(_set_crouch)
	hud.add_child(crouch_button)
	var pause := _button("DURDUR", Vector2(28, 650), Vector2(120, 48))
	pause.pressed.connect(_pause_to_menu)
	hud.add_child(pause)
	var footer := _label("© Ahmet BOZ tarafından YZ ile yaratıldı.", 13, Color(0, 0.48, 0.52))
	footer.position = Vector2(430, 690)
	footer.size = Vector2(420, 20)
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(footer)

	result_panel = _panel(Color(0.01, 0.02, 0.025, 0.97))
	ui_layer.add_child(result_panel)
	result_label = _label("ANTRENMAN SONUCU", 30, Color(0, 0.88, 0.92))
	result_label.position = Vector2(340, 190)
	result_label.size = Vector2(600, 230)
	result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_panel.add_child(result_label)
	var again := _button("TEKRAR OYNA", Vector2(390, 470), Vector2(220, 60))
	again.pressed.connect(_start_range)
	result_panel.add_child(again)
	var to_menu := _button("ANA MENU", Vector2(650, 470), Vector2(220, 60))
	to_menu.pressed.connect(_return_menu)
	result_panel.add_child(to_menu)

	records_panel = _panel(Color(0.01, 0.02, 0.025, 0.98))
	ui_layer.add_child(records_panel)
	var rh := _label("ANTRENMAN KAYITLARI", 34, Color(0, 0.88, 0.92))
	rh.position = Vector2(370, 145)
	rh.size = Vector2(540, 55)
	rh.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	records_panel.add_child(rh)
	var record_text := _label("", 23, Color(0.82, 0.9, 0.91))
	record_text.name = "RecordText"
	record_text.position = Vector2(350, 245)
	record_text.size = Vector2(580, 220)
	record_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	records_panel.add_child(record_text)
	var records_back := _button("GERI", Vector2(520, 510), Vector2(240, 58))
	records_back.pressed.connect(func(): records_panel.visible = false; menu_panel.visible = true)
	records_panel.add_child(records_back)

	settings_panel = _panel(Color(0.01, 0.02, 0.025, 0.98))
	ui_layer.add_child(settings_panel)
	var sh := _label("OYUN AYARLARI", 34, Color(0, 0.88, 0.92))
	sh.position = Vector2(400, 160)
	sh.size = Vector2(480, 50)
	settings_panel.add_child(sh)
	var sl := _label("BAKIS HASSASIYETI", 18, Color.WHITE)
	sl.position = Vector2(380, 250)
	sl.size = Vector2(250, 30)
	settings_panel.add_child(sl)
	sensitivity_slider = HSlider.new()
	sensitivity_slider.position = Vector2(380, 285)
	sensitivity_slider.size = Vector2(500, 35)
	sensitivity_slider.min_value = 0.001
	sensitivity_slider.max_value = 0.008
	sensitivity_slider.step = 0.0005
	sensitivity_slider.value = sensitivity
	sensitivity_slider.value_changed.connect(_on_sensitivity_changed)
	settings_panel.add_child(sensitivity_slider)
	var vl := _label("SES SEVIYESI", 18, Color.WHITE)
	vl.position = Vector2(380, 340)
	vl.size = Vector2(250, 30)
	settings_panel.add_child(vl)
	volume_slider = HSlider.new()
	volume_slider.position = Vector2(380, 375)
	volume_slider.size = Vector2(500, 35)
	volume_slider.min_value = -30
	volume_slider.max_value = 0
	volume_slider.value = volume_db
	volume_slider.value_changed.connect(_on_volume_changed)
	settings_panel.add_child(volume_slider)
	var close_settings := _button("GERI", Vector2(520, 470), Vector2(240, 58))
	close_settings.pressed.connect(_hide_settings)
	settings_panel.add_child(close_settings)

	reload_timer = Timer.new()
	reload_timer.one_shot = true
	reload_timer.timeout.connect(_finish_reload)
	add_child(reload_timer)
	splash_timer = Timer.new()
	splash_timer.one_shot = true
	splash_timer.timeout.connect(_finish_splash)
	add_child(splash_timer)
	menu_panel.visible = false
	hud.visible = false
	result_panel.visible = false
	settings_panel.visible = false
	records_panel.visible = false

func _panel(color: Color) -> Control:
	var p := Control.new()
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = color
	p.add_child(bg)
	return p

func _label(value: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = value
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

func _button(value: String, pos: Vector2, size: Vector2) -> Button:
	var b := Button.new()
	b.text = value
	b.position = pos
	b.size = size
	b.add_theme_font_size_override("font_size", 19)
	b.add_theme_color_override("font_color", Color(0, 0.9, 0.92))
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.09, 0.1, 0.96)
	style.border_color = Color(0, 0.65, 0.7)
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	b.add_theme_stylebox_override("normal", style)
	return b

func _add_hold_button(parent: Control, text_value: String, pos: Vector2, size: Vector2, direction: String) -> void:
	var b := _button(text_value, pos, size)
	b.button_down.connect(func(): _set_move(direction, true))
	b.button_up.connect(func(): _set_move(direction, false))
	parent.add_child(b)

func _set_crouch(value: bool) -> void:
	crouching = value
	if camera:
		camera.position.y = 1.0 if value else 1.65

func _set_move(direction: String, value: bool) -> void:
	match direction:
		"forward": move_forward = value
		"back": move_backward = value
		"left": move_left = value
		"right": move_right = value

func _build_audio() -> void:
	audio_player = AudioStreamPlayer.new()
	audio_player.volume_db = volume_db
	add_child(audio_player)
	var rate := 22050
	var count := 3300
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in range(count):
		var t := float(i) / float(count)
		var envelope := exp(-t * 22.0) * (1.0 - t)
		var sample := clampf((sin(float(i) * 0.075) * 0.32 + randf_range(-1.0, 1.0) * 0.72) * envelope, -1.0, 1.0)
		bytes.encode_s16(i * 2, int(sample * 32767.0))
	prototype_shot_stream = AudioStreamWAV.new()
	prototype_shot_stream.format = AudioStreamWAV.FORMAT_16_BITS
	prototype_shot_stream.mix_rate = rate
	prototype_shot_stream.stereo = false
	prototype_shot_stream.data = bytes

func _load_settings() -> void:
	settings_config.load("user://atis_talimi.cfg")
	sensitivity = float(settings_config.get_value("controls", "sensitivity", 0.003))
	volume_db = float(settings_config.get_value("audio", "volume_db", -8.0))
	best_score = int(settings_config.get_value("records", "best_score", 0))
	best_accuracy = float(settings_config.get_value("records", "best_accuracy", 0.0))
	completed_sessions = int(settings_config.get_value("records", "completed_sessions", 0))
	total_shots = int(settings_config.get_value("records", "total_shots", 0))
	total_hits = int(settings_config.get_value("records", "total_hits", 0))

func _save_settings() -> void:
	settings_config.set_value("controls", "sensitivity", sensitivity)
	settings_config.set_value("audio", "volume_db", volume_db)
	settings_config.set_value("records", "best_score", best_score)
	settings_config.set_value("records", "best_accuracy", best_accuracy)
	settings_config.set_value("records", "completed_sessions", completed_sessions)
	settings_config.set_value("records", "total_shots", total_shots)
	settings_config.set_value("records", "total_hits", total_hits)
	settings_config.save("user://atis_talimi.cfg")

func _show_splash() -> void:
	splash_panel.visible = true
	menu_panel.visible = false
	hud.visible = false
	splash_timer.start(3.0)
	_play_prototype_shot()

func _finish_splash() -> void:
	splash_finished = true
	splash_panel.visible = false
	menu_panel.visible = true

func _select_weapon(index: int) -> void:
	weapon_index = clampi(index, 0, WEAPONS.size() - 1)
	ammo = int(WEAPONS[weapon_index]["mag"])
	is_reloading = false
	if reload_timer: reload_timer.stop()
	if weapon_root: _rebuild_weapon_model()
	if weapon_label:
		weapon_label.text = str(WEAPONS[weapon_index]["name"]) + "  •  " + str(WEAPONS[weapon_index]["kind"])
	_update_hud()

func _on_mode_selected(index: int) -> void:
	mode_index = clampi(index, 0, MODES.size() - 1)

func _start_range() -> void:
	if not camera or not target_root: return
	result_panel.visible = false
	settings_panel.visible = false
	menu_panel.visible = false
	hud.visible = true
	session_active = true
	trigger_held = false
	aiming = false
	ammo = int(WEAPONS[weapon_index]["mag"])
	shots = 0
	hits = 0
	misses = 0
	score = 0
	elapsed = 0.0
	is_reloading = false
	fire_timer = 0.0
	reload_timer.stop()
	camera.position = Vector3(0, 1.65 if not crouching else 1.0, 8)
	camera.rotation = Vector3.ZERO
	joystick_vector = Vector2.ZERO
	sprinting = false
	_spawn_targets()
	_update_hud()
	status_label.text = "ANTRENMAN BASLADI"
	ads_button.text = "NISAN AL"

func _pause_to_menu() -> void:
	session_active = false
	trigger_held = false
	hud.visible = false
	menu_panel.visible = true

func _return_menu() -> void:
	result_panel.visible = false
	menu_panel.visible = true

func _finish_session(reason: String) -> void:
	if not session_active: return
	session_active = false
	trigger_held = false
	hud.visible = false
	result_panel.visible = true
	var ratio := 0.0
	if shots > 0: ratio = float(hits) * 100.0 / float(shots)
	completed_sessions += 1
	total_shots += shots
	total_hits += hits
	best_score = maxi(best_score, score)
	best_accuracy = maxf(best_accuracy, ratio)
	_save_settings()
	result_label.text = "ANTRENMAN TAMAMLANDI\n" + reason + "\n\nATIS: %d     ISABET: %d     ISKALAMA: %d\nISABET ORANI: %.1f%%\nPUAN: %d\n\nKISISEL REKOR: %d\nEN IYI ISABET: %.1f%%\nTAMAMLANAN ANTRENMAN: %d" % [shots, hits, misses, ratio, score, best_score, best_accuracy, completed_sessions]

func _show_records() -> void:
	menu_panel.visible = false
	records_panel.visible = true
	var record_text := records_panel.get_node_or_null("RecordText") as Label
	if record_text:
		record_text.text = "KISISEL EN YUKSEK PUAN: %d\nEN IYI ISABET ORANI: %.1f%%\nTAMAMLANAN ANTRENMAN: %d\nTOPLAM ATIS: %d\nTOPLAM ISABET: %d" % [best_score, best_accuracy, completed_sessions, total_shots, total_hits]

func _show_settings() -> void:
	menu_panel.visible = false
	settings_panel.visible = true

func _hide_settings() -> void:
	settings_panel.visible = false
	menu_panel.visible = true

func _on_sensitivity_changed(value: float) -> void:
	sensitivity = value
	_save_settings()

func _on_volume_changed(value: float) -> void:
	volume_db = value
	audio_player.volume_db = value
	_save_settings()

func _toggle_ads() -> void:
	aiming = not aiming
	ads_button.text = "NORMAL" if aiming else "NISAN AL"

func _on_trigger_down() -> void:
	trigger_held = true
	_fire()

func _on_trigger_up() -> void:
	trigger_held = false

func _fire() -> void:
	if not session_active or is_reloading or fire_timer > 0.0: return
	if ammo <= 0:
		_reload()
		return
	ammo -= 1
	shots += 1
	recoil = minf(recoil + 0.7, 1.6)
	if muzzle_flash: muzzle_flash.visible = true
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
			var points := 200 if mode_index == 4 else 100
			score += points
			status_label.text = "ISABET! +%d" % points
			status_label.add_theme_color_override("font_color", Color(0.1, 1, 0.55))
		else:
			misses += 1
			status_label.text = "HEDEF DISI"
			status_label.add_theme_color_override("font_color", Color(1, 0.75, 0.25))
	else:
		misses += 1
		status_label.text = "HEDEF DISI"
	fire_timer = 60.0 / float(WEAPONS[weapon_index]["rpm"])
	_update_hud()
	if mode_index == 2 and shots >= 30: _finish_session("30 MERMI TAMAMLANDI")
	elif mode_index == 4 and shots >= 10: _finish_session("10 ATIŞLIK HASSASIYET TESTI")
	elif ammo == 0: _reload()

func _reload() -> void:
	if is_reloading or ammo == int(WEAPONS[weapon_index]["mag"]): return
	is_reloading = true
	trigger_held = false
	status_label.text = "SARJOR DEGISTIRILIYOR..."
	status_label.add_theme_color_override("font_color", Color(1, 0.75, 0.2))
	reload_timer.start(float(WEAPONS[weapon_index]["reload"]))

func _finish_reload() -> void:
	ammo = int(WEAPONS[weapon_index]["mag"])
	is_reloading = false
	status_label.text = "HAZIR"
	status_label.add_theme_color_override("font_color", Color(0, 0.9, 0.7))
	_update_hud()

func _update_hud() -> void:
	if ammo_label: ammo_label.text = "%d / %d" % [ammo, reserve]
	if stats_label:
		var ratio := 0.0
		if shots > 0: ratio = float(hits) * 100.0 / float(shots)
		stats_label.text = "ATIS %d   ISABET %d   ORAN %.0f%%" % [shots, hits, ratio]

func _update_timer() -> void:
	if not timer_label: return
	if mode_index == 1:
		timer_label.text = "KALAN: %02d SN" % int(maxf(0, 60.0 - elapsed))
	elif mode_index == 2:
		timer_label.text = "KALAN MERMI: %d" % max(0, 30 - shots)
	elif mode_index == 3:
		timer_label.text = "HAREKETLI HEDEF ANTRENMANI"
	elif mode_index == 4:
		timer_label.text = "KESKIN NISANCI: %02d:%02d" % [int(elapsed) / 60, int(elapsed) % 60]
	elif mode_index == 5:
		timer_label.text = "TEPKI ANTRENMANI: %02d:%02d" % [int(elapsed) / 60, int(elapsed) % 60]
	else:
		timer_label.text = "SURE: %02d:%02d" % [int(elapsed) / 60, int(elapsed) % 60]

func _play_prototype_shot() -> void:
	if prototype_shot_stream:
		audio_player.stream = prototype_shot_stream
		audio_player.play()

func _unhandled_input(event: InputEvent) -> void:
	if not session_active: return
	if event is InputEventScreenTouch:
		if event.pressed:
			look_touch = event.index
			last_touch = event.position
		elif event.index == look_touch:
			look_touch = -1
	elif event is InputEventScreenDrag and event.index == look_touch:
		var drag: Vector2 = event.position - last_touch
		last_touch = event.position
		camera.rotate_y(-drag.x * sensitivity)
		camera.rotation.x = clampf(camera.rotation.x - drag.y * sensitivity, deg_to_rad(-65), deg_to_rad(65))
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		camera.rotate_y(-event.relative.x * sensitivity)
		camera.rotation.x = clampf(camera.rotation.x - event.relative.y * sensitivity, deg_to_rad(-65), deg_to_rad(65))
	elif event is InputEventKey and event.pressed and event.keycode == KEY_SPACE:
		_fire()
