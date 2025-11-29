extends Spatial

#############################################
### Keeps track of the actors current visible equipment meshes and slots
###	Handles equipment changes by replacing the slot's MeshInstance.mesh
### with a new loaded mesh resource
###	Copies all found and matching Blendshape values from the main Skin MeshInstance to new 
### equiped MeshInstances

var skin : MeshInstance
# Recursively search for a MeshInstance with the given name
# This is more robust than hardcoded paths, as the skeleton structure might vary between FBX imports
var hair : MeshInstance
var torso : MeshInstance
var legs : MeshInstance
var feet : MeshInstance
var hands : MeshInstance
var skeleton : Skeleton


### dictionary that holds all found and matching MeshInstance Nodes / equipment slots
var armature : Dictionary = {
	"skin" : null,
	"hair" : null,
	"torso" : null,
	"legs" : null,
	"feet" : null,
	"hands" : null
}

# signal changed_appearance(appearance)
# signal changed_equipment(equipment)

func _ready():
	
	### find the skeleton and all available, matching mesh nodes
	# Recursive search for skeleton
	var stack = [self]
	while stack:
		var node = stack.pop_back()
		if node is Skeleton:
			skeleton = node
			break
		for child in node.get_children():
			stack.push_back(child)
	
	if skeleton:
		print("DEBUG: Actor_Mesh_Equipment found skeleton: ", skeleton.get_path())
		_find_meshes_recursive(skeleton)
	else:
		print("ERROR: Actor_Mesh_Equipment could NOT find skeleton!")

var equipped_clothing := {}
var current_assets := {} # slot -> asset_id

func _find_meshes_recursive(node: Node):
	if node is MeshInstance:
		var node_name_lower = node.name.to_lower()
		if node_name_lower == "skin" or node_name_lower.begins_with("body"):
			skin = node
			armature["skin"] = skin
		elif node_name_lower == "hair":
			hair = node
			armature["hair"] = hair
		elif node_name_lower == "torso" or node_name_lower == "top":
			torso = node
			armature["torso"] = torso
		elif node_name_lower == "legs" or node_name_lower == "bottom":
			legs = node
			armature["legs"] = legs
		elif node_name_lower == "feets" or node_name_lower == "feet" or node_name_lower == "shoes":
			feet = node
			armature["feet"] = feet
		elif node_name_lower == "hands" or node_name_lower == "gloves":
			hands = node
			armature["hands"] = hands
	
	for child in node.get_children():
		_find_meshes_recursive(child)


func change_slot_mesh( slot_name : String , new_item ):
	if equipped_clothing.has(slot_name):
		if is_instance_valid(equipped_clothing[slot_name]):
			equipped_clothing[slot_name].queue_free()
		equipped_clothing.erase(slot_name)

	if new_item is PackedScene:
		var new_clothing_node = new_item.instance()
		skeleton.add_child(new_clothing_node)
		equipped_clothing[slot_name] = new_clothing_node
		
		# Recursively find MeshInstances and set skeleton path
		var stack = [new_clothing_node]
		while stack.size() > 0:
			var node = stack.pop_back()
			if node is MeshInstance:
				node.skeleton = node.get_path_to(skeleton)
			for c in node.get_children():
				stack.push_back(c)

		if skin:
			if new_clothing_node.has_method("get_blend_shape_count"):
				copy_blendshape_values_from_skin_to_equipment(new_clothing_node)
					
					
					
	
func _on_changed_blendshape_value(blendshape_name, value):
	change_character_blendshape(blendshape_name, value)
	

func change_character_blendshape(blendshape_name : String, new_blendshape_value : float):
	
	### applies a new blendshape value to the main skin, than to all current equipment with 
	### matching blendshapes
	# Copy blend shapes from the skin mesh to the equipment mesh
	# This ensures that clothing deforms correctly with the body (e.g. breathing, muscle flexes)
	
	
	### limit the incoming slider values for safety as our blendshapes range between 0 and 1
	new_blendshape_value = clamp(new_blendshape_value, 0.0, 1.0)
	
	### if we can't find a main skin mesh no point in proceeding
	if skin:

		### create the string path to the blendshape value
		var blendshape_path_to_value = "blend_shapes/%s" % blendshape_name
		
		### if we find the blendshape we can start applying the new value
		if skin.get(blendshape_path_to_value) != null:
			
			### apply the new blendshape value to our skin mesh
			skin.set(blendshape_path_to_value, new_blendshape_value)

			### also apply the value to all equiped items with matching blendshape names to 
			### prevent clipping
			for key in armature.keys():
				
				### skip the skin mesh
				if key == "skin":
					continue
				
				### if we get a value other than null it means that the mesh has this blendshape
				if armature[key] and armature[key].get(blendshape_path_to_value) != null:
						
					### apply the new blendshape value to our euqipment mesh
					armature[key].set(blendshape_path_to_value, new_blendshape_value)



func copy_blendshape_values_from_skin_to_equipment(equipment):
	
	### copies all matching blendshape values from the main actor skin to new equipment
	
	if not skin.mesh is ArrayMesh:
		return

	for blendshape_inx in skin.mesh.get_blend_shape_count():
		var blendshape_name = skin.mesh.get_blend_shape_name( blendshape_inx )
		var blendshape_path_to_value = "blend_shapes/%s" % blendshape_name
		if equipment.get(blendshape_path_to_value) != null:
			equipment.set(blendshape_path_to_value, skin.get(blendshape_path_to_value))
			


func change_asset(asset_id):
			
	### get the asset loadpath from our mesh library
	var mesh_library = NetworkManager.mesh_library
	
	if mesh_library:
		var asset_dict : Dictionary = mesh_library.get(asset_id)
		print("DEBUG: change_asset called for ", asset_id, " found dict: ", asset_dict)
		
		if asset_dict:
			var slot_name = asset_dict.get("slot")
			var new_mesh_path = asset_dict.get("path")
			print("DEBUG: Loading mesh for slot: ", slot_name, " from path: ", new_mesh_path)
						
			if slot_name and new_mesh_path:
				if new_mesh_path == "none":
					change_slot_mesh( slot_name , null)
					current_assets[slot_name] = asset_id
				else:
					var new_mesh = load(new_mesh_path)
					if new_mesh:
						print("DEBUG: Mesh loaded successfully: ", new_mesh)
						change_slot_mesh( slot_name , new_mesh )
						current_assets[slot_name] = asset_id
						
						# Apply transform corrections
						if equipped_clothing.has(slot_name):
							var node = equipped_clothing[slot_name]
							
							# Rotation
							if asset_dict.has("rotation"):
								var rot_deg = asset_dict["rotation"]
								node.rotation_degrees = rot_deg
								print("DEBUG: Applied rotation correction: ", rot_deg)
								
							# Scale
							if asset_dict.has("scale"):
								var s = asset_dict["scale"]
								node.scale = s
								print("DEBUG: Applied scale correction: ", s)
						
						# Verify visibility
						if equipped_clothing.has(slot_name):
							var node = equipped_clothing[slot_name]
							print("DEBUG: Added node: ", node.name, " Visible: ", node.visible, " Transform: ", node.transform)
							if node is Spatial:
								print("DEBUG: Node Global Transform: ", node.global_transform)
					else:
						print("ERROR: Failed to load mesh from path: ", new_mesh_path)

