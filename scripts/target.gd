extends Node3D

var hits := 0
var body: StaticBody3D
var hit_label: Label3D
var plate: MeshInstance3D
var plate_material: StandardMaterial3D
var home_position := Vector3.ZERO
var phase := 0.0
var hit_flash := 0.0

func _ready() -> void:
	home_position = position
	phase = randf_range(0.0, TAU)
	body = StaticBody3D.new()
	add_child(body)
	plate = MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.9, 1.5, 0.12)
	plate.mesh = mesh
	plate_material = StandardMaterial3D.new()
	plate_material.albedo_color = Color(0.42, 0.46, 0.43)
	plate_material.metallic = 0.48
	plate_material.roughness = 0.62
	plate.material_override = plate_material
	body.add_child(plate)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.9, 1.5, 0.12)
	shape.shape = box
	body.add_child(shape)
	body.set_meta("target_owner", self)
	body.set_script(load("res://scripts/target_body.gd"))

	# Siluet basligi ve govde merkezindeki isabet halkalari
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.22
	head_mesh.height = 0.44
	head.mesh = head_mesh
	head.position = Vector3(0, 0.94, 0)
	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color(0.38, 0.42, 0.4)
	head_mat.metallic = 0.35
	head.material_override = head_mat
	add_child(head)

	var ring := MeshInstance3D.new()
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.13
	ring_mesh.outer_radius = 0.17
	ring.mesh = ring_mesh
	ring.position = Vector3(0, 0.12, -0.075)
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.02, 0.78, 0.76)
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(0.0, 0.3, 0.28)
	ring.material_override = ring_mat
	add_child(ring)

	hit_label = Label3D.new()
	hit_label.text = "0"
	hit_label.position = Vector3(0, -0.92, -0.09)
	hit_label.font_size = 42
	hit_label.modulate = Color(0.0, 0.9, 0.8)
	add_child(hit_label)

func _process(delta: float) -> void:
	# Poligon hedefleri hafif salinimla canli tutulur.
	position.x = home_position.x + sin(Time.get_ticks_msec() * 0.00045 + phase) * 0.42
	if hit_flash > 0.0:
		hit_flash = maxf(0.0, hit_flash - delta)
		var strength := hit_flash / 0.16
		plate_material.albedo_color = Color(0.42, 0.46, 0.43).lerp(Color(0.1, 1.0, 0.72), strength)
		plate.scale = Vector3.ONE * (1.0 + (1.0 - strength) * 0.035)
	else:
		plate_material.albedo_color = Color(0.42, 0.46, 0.43)
		plate.scale = plate.scale.lerp(Vector3.ONE, delta * 8.0)

func register_hit() -> void:
	hits += 1
	hit_flash = 0.16
	if hit_label:
		hit_label.text = str(hits)
