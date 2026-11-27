extends Node3D

@export var motion_enabled := false
@export_range(0, 2) var target_kind := 0

var hits := 0
var body: StaticBody3D
var plate: MeshInstance3D
var plate_material: StandardMaterial3D
var hit_label: Label3D
var home_position := Vector3.ZERO
var phase := 0.0
var hit_flash := 0.0
var move_speed := 0.7
var base_color := Color(0.42, 0.46, 0.43)

func _ready() -> void:
	home_position = position
	phase = randf_range(0.0, TAU)
	move_speed = randf_range(0.45, 1.0)
	base_color = Color(0.42, 0.46, 0.43) if target_kind == 0 else (Color(0.88, 0.84, 0.68) if target_kind == 1 else Color(0.32, 0.39, 0.43))

	body = StaticBody3D.new()
	add_child(body)
	plate = MeshInstance3D.new()
	if target_kind == 0:
		var silhouette := BoxMesh.new()
		silhouette.size = Vector3(0.9, 1.5, 0.12)
		plate.mesh = silhouette
	else:
		var disc_mesh := CylinderMesh.new()
		disc_mesh.top_radius = 0.72 if target_kind == 1 else 0.48
		disc_mesh.bottom_radius = disc_mesh.top_radius
		disc_mesh.height = 0.12
		plate.mesh = disc_mesh
		plate.rotation_degrees.x = 90
	plate.material_override = StandardMaterial3D.new()
	plate_material = plate.material_override as StandardMaterial3D
	plate_material.albedo_color = base_color
	plate_material.metallic = 0.48 if target_kind != 1 else 0.05
	plate_material.roughness = 0.62
	body.add_child(plate)

	var shape := CollisionShape3D.new()
	if target_kind == 0:
		var box := BoxShape3D.new()
		box.size = Vector3(0.9, 1.5, 0.12)
		shape.shape = box
	else:
		var disc := CylinderShape3D.new()
		disc.radius = 0.72 if target_kind == 1 else 0.48
		disc.height = 0.12
		shape.shape = disc
		shape.rotation_degrees.x = 90
	body.add_child(shape)
	body.set_script(load("res://scripts/target_body.gd"))

	if target_kind == 0:
		var head := MeshInstance3D.new()
		var head_mesh := SphereMesh.new()
		head_mesh.radius = 0.22
		head_mesh.height = 0.44
		head.mesh = head_mesh
		head.position = Vector3(0, 0.94, 0)
		var head_mat := StandardMaterial3D.new()
		head_mat.albedo_color = Color(0.38, 0.42, 0.4)
		head.material_override = head_mat
		add_child(head)

	var ring := MeshInstance3D.new()
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.13 if target_kind != 1 else 0.42
	ring_mesh.outer_radius = 0.17 if target_kind != 1 else 0.46
	ring.mesh = ring_mesh
	ring.rotation_degrees.x = 90 if target_kind != 0 else 0
	ring.position = Vector3(0, 0.12 if target_kind == 0 else 0.0, -0.075 if target_kind == 0 else -0.075)
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.02, 0.78, 0.76) if target_kind != 1 else Color(0.82, 0.12, 0.08)
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(0, 0.3, 0.28)
	ring.material_override = ring_mat
	add_child(ring)

	hit_label = Label3D.new()
	hit_label.text = "0"
	hit_label.position = Vector3(0, -0.92 if target_kind == 0 else -0.62, -0.09)
	hit_label.font_size = 42
	hit_label.modulate = Color(0, 0.9, 0.8)
	add_child(hit_label)

func _process(delta: float) -> void:
	if motion_enabled:
		position.x = home_position.x + sin(Time.get_ticks_msec() * 0.001 * move_speed + phase) * 2.1
	if hit_flash > 0.0:
		hit_flash = maxf(0.0, hit_flash - delta)
		var strength := hit_flash / 0.18
		plate_material.albedo_color = base_color.lerp(Color(0.1, 1.0, 0.72), strength)
		plate.scale = Vector3.ONE * (1.0 + (1.0 - strength) * 0.04)
	else:
		plate_material.albedo_color = base_color
		plate.scale = plate.scale.lerp(Vector3.ONE, delta * 8.0)

func register_hit() -> void:
	hits += 1
	hit_flash = 0.18
	if hit_label:
		hit_label.text = str(hits)
