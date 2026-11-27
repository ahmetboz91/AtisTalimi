extends StaticBody3D

func register_hit() -> void:
	var owner_node = get_parent()
	if owner_node and owner_node.has_method("register_hit"):
		owner_node.register_hit()
