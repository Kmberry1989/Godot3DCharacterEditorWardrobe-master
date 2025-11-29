extends Spatial

##################################################
### Character Editor node
### Uses a Viewport for the 3d character to allow for additonal independent scene elements
### e.g. lightchanges, other characters, animated scene backgrounds, ...
###
###	Place your own character 'Skeleton' node as a child of the 'Actor' node
### Add MeshInstance nodes to the skeleton and match the names for the equipmentslots



###############
###  SETUP  ###
###############
###
### dictionary that holds all asset_id's and their resource loading paths
### in a real game should be replaced with an autoload accessable by all other nodes that need to load meshes
### dummy placeholders to give you an idea, replace with your own image filenames / asset_id's and mesh resource paths
### dictionary that holds all asset_id's and their resource loading paths
### in a real game should be replaced with an autoload accessable by all other nodes that need to load meshes
### dummy placeholders to give you an idea, replace with your own image filenames / asset_id's and mesh resource paths
var mesh_library : Dictionary = {} # Moved to NetworkManager

### renames the sometimes ugly blendshape names to more userfriendly names before displaying them
var blendshape_renames : Dictionary = {
	"BlendShape1" : "First Blendshape",
	"BlendShape2" : "Second Blendshape",
	"BlendShape3" : "Third Blendshape",
}

### links the blendshape names to an appropriated category to later add them to the right menu
var blendshape_to_category : Dictionary = {
	"BlendShape1" : "torso",
	"BlendShape2" : "legs",
	"BlendShape3" : "feet"
}





### holds access to the container nodes by category key
### gets 'category:node' pairs on _ready() from the export nodepaths
var category_to_node : Dictionary = {}

export(PackedScene) onready var animated_background_scene

var actor : Spatial
var character_property_template : PackedScene = preload("res://gui/character_editor/Character_Editor_Property.tscn")

onready var mannequin = $ViewportContainer/Viewport/Character_Mannequin
onready var camera = $ViewportContainer/Viewport/Character_Mannequin/Character_Mannequin_Camera



func _ready():
	
	### if we have an animated background add it to the scene
	if animated_background_scene:
		add_child(animated_background_scene.instance())
		
	mesh_library = NetworkManager.mesh_library
		
	
	### check if we have a skeleton and actor at the right position before we explode in a thousand error messages
	### check if we have a skeleton and actor at the right position before we explode in a thousand error messages
	var actor_node = get_node("ViewportContainer/Viewport/Character_Mannequin/Actor")
	var skeleton_node = null
	
	if actor_node:
		actor = actor_node
		# Find skeleton recursively or check common paths
		if actor.has_node("Skeleton"):
			skeleton_node = actor.get_node("Skeleton")
		elif actor.has_node("RootNode/Skeleton"):
			skeleton_node = actor.get_node("RootNode/Skeleton")
		else:
			# Recursive search
			var stack = [actor]
			while stack:
				var node = stack.pop_back()
				if node is Skeleton:
					skeleton_node = node
					break
				for child in node.get_children():
					stack.push_back(child)
	
	if skeleton_node:
		
		### assigning and connect all the nodes from the export nodepaths
		assign_nodepaths()
		
		
		### loop through all available blendshapes on the main actor skin
		if actor.skin and actor.skin.mesh and actor.skin.mesh is ArrayMesh:
			for blendshape_inx in actor.skin.mesh.get_blend_shape_count():
				
				### find the blendshape name
				var blendshape_name = actor.skin.mesh.get_blend_shape_name( blendshape_inx )
				
				### find the right category for this blendshape
				var blendshape_category = blendshape_to_category.get(blendshape_name)
				
				### if we have no category setup for this blendshape ignore it
				if not blendshape_category:
					continue
				
				var new_blendshape_slider : HSlider = character_property_template.instance()
				
				### rename our blendshape name to something more user friendly for the label
				new_blendshape_slider.display_text = blendshape_renames.get(blendshape_name, blendshape_name)
				new_blendshape_slider.blendshape_name = blendshape_name
				
				### find the right container node with the help of our dict and add the new slider
				category_to_node[blendshape_category].add_child(new_blendshape_slider)
				
				### connect the slider with our actor node so everytime the value changes the blendshapes get updated
				new_blendshape_slider.connect("changed_blendshape_value", actor, "_on_changed_blendshape_value")

		

	### connect with our camera so we know when the current camera spin has ended
	camera.connect("camera_spin_finished", self , "_on_camera_spin_finished")
	
	
	



	
func _on_camera_spin_finished():
	
	### code that should execute when the camera has finished spinning to a new bodypart
	
	pass
	

	




func _on_confirm_button_pressed():
	# Pass appearance data to NetworkManager
	var appearance_data = {}
	
	# Gather equipped items from the actor's equipment script
	if actor.has_method("get_equipped_items"):
		appearance_data = actor.get_equipped_items()
	else:
		# Fallback: Manually check the dictionary in Actor_Mesh_Equipment if get_equipped_items doesn't exist
		# But we should probably add that method to Actor_Mesh_Equipment.gd
		# For now, let's assume we can access the 'equipped_clothing' dictionary directly if it's a script var
		if "equipped_clothing" in actor:
			# We need to save the Asset IDs, not the nodes. 
			# The current Actor_Mesh_Equipment.gd stores nodes in equipped_clothing.
			# We need to track which ASSET ID was used.
			pass
			
	# Actually, Character_Generator tracks asset clicks. 
	# Let's look at _on_changed_asset in Actor_Mesh_Equipment.gd. 
	# It receives an asset_id. We should store the current asset_id for each slot in Actor_Mesh_Equipment.
	
	if "current_assets" in actor:
		appearance_data = actor.current_assets
	
	print("DEBUG: Character_Generator sending appearance: ", appearance_data)
	NetworkManager.update_player_appearance(appearance_data)
	
	get_tree().change_scene("res://gui/lobby/Lobby.tscn")


func _on_cancel_button_pressed():
	get_tree().quit()
	### return to the scene before the character editor opened
	
	
	
func assign_nodepaths() -> void:
	
	### assigns and connects all the nodes from the export nodepaths
	
	head_properties_container = get_node(head_properties_path)
	torso_properties_container = get_node(torso_properties_path)
	legs_properties_container = get_node(legs_properties_path)
	feet_properties_container = get_node(feet_properties_path)
	category_to_node["head"] = head_properties_container
	category_to_node["torso"] = torso_properties_container
	category_to_node["legs"] = legs_properties_container
	category_to_node["feet"] = feet_properties_container
	
	hair_assets_gridcontainer = get_node(hair_assets_gridcontainer_path)
	torso_assets_gridcontainer = get_node(torso_assets_gridcontainer_path)
	legs_assets_gridcontainer = get_node(legs_assets_gridcontainer_path)
	feet_assets_gridcontainer = get_node(feet_assets_gridcontainer_path)
	for asset in hair_assets_gridcontainer.get_children():
		asset.connect("character_asset_clicked", actor, "change_asset")
	for asset in torso_assets_gridcontainer.get_children():
		asset.connect("character_asset_clicked", actor, "change_asset")
	for asset in legs_assets_gridcontainer.get_children():
		asset.connect("character_asset_clicked", actor, "change_asset")
	for asset in feet_assets_gridcontainer.get_children():
		asset.connect("character_asset_clicked", actor, "change_asset")


### nodepath picker for all script relevant nodes for comfort
### rearranging the node structure for the ui and then retyping all the paths is no fun afterall
### placed at the bottom because you guys take up way to much space at the top!
export(NodePath) onready var head_properties_path
export(NodePath) onready var torso_properties_path
export(NodePath) onready var legs_properties_path
export(NodePath) onready var feet_properties_path
var head_properties_container : VBoxContainer
var torso_properties_container : VBoxContainer
var legs_properties_container : VBoxContainer
var feet_properties_container : VBoxContainer

export(NodePath) onready var hair_assets_gridcontainer_path
export(NodePath) onready var torso_assets_gridcontainer_path
export(NodePath) onready var legs_assets_gridcontainer_path
export(NodePath) onready var feet_assets_gridcontainer_path
var hair_assets_gridcontainer : GridContainer
var torso_assets_gridcontainer : GridContainer
var legs_assets_gridcontainer : GridContainer
var feet_assets_gridcontainer : GridContainer
