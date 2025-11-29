extends SceneTree

func _init():
	var scene = load("res://characters/KyleUn.tscn").instance()
	print_tree_recursive(scene)
	quit()

func print_tree_recursive(node, indent=""):
	print(indent + node.name + " (" + node.get_class() + ")")
	for child in node.get_children():
		print_tree_recursive(child, indent + "  ")
