extends Node3D

var hits := 0
var body: StaticBody3D
var hit_label: Label3D

func _ready() -> void:
	body = StaticBody3D.new()
	add_child(body)
	var plate := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.9, 1.5, 0.12)
	plate.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.62, 0.66, 0.62)
	mat.metallic = 0.35
	plate.material_override = mat
	body.add_child(plate)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.9, 1.5, 0.12)
	shape.shape = box
	body.add_child(shape)
	body.set_meta("target_owner", self)
	body.set_script(load("res://scripts/target_body.gd"))
	hit_label = Label3D.new()
	hit_label.text = "0"
	hit_label.position = Vector3(0, 0, -0.09)
	hit_label.font_size = 48
	hit_label.modulate = Color(0.0, 0.9, 0.8)
	add_child(hit_label)

func register_hit() -> void:
	hits += 1
	if hit_label:
		hit_label.text = str(hits)
