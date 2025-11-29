extends KinematicBody

const GRAVITY = -24.8
const MAX_SPEED = 20.0
const JUMP_SPEED = 18.0
const ACCEL = 4.5
const DEACCEL = 16.0
const LUNGE_SPEED = 10.0 # Speed boost during attack

var vel = Vector3()
var dir = Vector3()

var player_name = ""

puppet var puppet_pos = Vector3()
puppet var puppet_vel = Vector3()
puppet var puppet_rot = Vector3()

# Combat Variables
enum State {IDLE, MOVE, ATTACK, HIT, CROUCH}
var state = State.IDLE
var anim_player: AnimationPlayer

# Combo System
var combo_count = 0
var max_combo = 3
var last_attack_time = 0.0
var combo_window = 1.0 # Time in seconds to chain next attack
var can_attack = true
var attack_buffered = false
var opponent = null

# Animations
var anims = {}

func _ready():
	# Load animations
	# Using .anim files directly as they are more reliable than runtime FBX loading for animations
	anims = {
		"idle": "res://animations/idle.anim",
		"walk": "res://animations/walk.anim",
		"punch": "res://animations/punch.anim",
		"punch2": "res://animations/punch1.anim", # Second hit in combo
		"kick": "res://animations/kick.anim", # Finisher
		"hit": "res://animations/reaction.anim"
	}

	var is_master = false
	if get_tree().network_peer:
		is_master = is_network_master()
		print("DEBUG: Network Peer is active. Is Master: ", is_master)
	else:
		is_master = (name == "1")
		print("DEBUG: No Network Peer. Local testing. Is Master: ", is_master)
		
	if is_master:
		$Camera.make_current()
		# Force position reset to avoid falling into void if spawn is bad
		if name == "1":
			translation = Vector3(0, 5, 0)
			print("DEBUG: Resetting Player 1 position to (0, 5, 0)")
	else:
		$Camera.clear_current()
		
	# Load character model
	var char_scene = load("res://characters/KyleUn.tscn").instance()
	add_child(char_scene)
	
	# Setup AnimationPlayer
	if char_scene.has_node("AnimationPlayer"):
		print("DEBUG: Player.gd v2.2 - Syntax Fix")
		print("DEBUG: AnimationPlayer found in char_scene")
		anim_player = char_scene.get_node("AnimationPlayer")
		
		var anim_sources = {
			"idle": ["res://animations/idle.fbx"],
			"walk": ["res://animations/walk.fbx"],
			"punch": ["res://animations/punch.fbx"],
			"punch2": ["res://animations/punch1.fbx"],
			"kick": ["res://animations/Kicking.fbx"],
			"hit": ["res://animations/Reaction.fbx"]
		}
		
		# Find the real Skeleton path relative to AnimationPlayer's ROOT NODE
		var _skeleton_path_prefix = "Skeleton:"
		var real_skeleton_path = ""
		var anim_root = char_scene # Default to char_scene
		if anim_player.has_node(anim_player.root_node):
			anim_root = anim_player.get_node(anim_player.root_node)
		
		# Search for Skeleton in children
		var stack = [char_scene]
		while stack.size() > 0:
			var node = stack.pop_front()
			if node is Skeleton:
				real_skeleton_path = anim_root.get_path_to(node)
				print("DEBUG: Found Skeleton at (relative to root): ", real_skeleton_path)
				break
			for c in node.get_children():
				stack.push_back(c)
		
		if real_skeleton_path == "":
			print("ERROR: Could not find Skeleton node in char_scene hierarchy")
		
		for a in anim_sources:

			for path in anim_sources[a]:
				# print("DEBUG: Attempting to load ", a, " from ", path)
				if path.ends_with(".res") or path.ends_with(".anim"):
					var anim_res = load(path)
					if anim_res and anim_res is Animation:
						pass
				
				if path.ends_with(".fbx"):
					var fbx_scene = load(path)
					if fbx_scene:
						var fbx_instance = fbx_scene.instance()
						if fbx_instance:
							var found_anim = null
							if fbx_instance.has_node("AnimationPlayer"):
								var fbx_anim_player = fbx_instance.get_node("AnimationPlayer")
								var anim_list = fbx_anim_player.get_animation_list()
								if anim_list.size() > 0:
									found_anim = fbx_anim_player.get_animation(anim_list[0])
							else:
								# BFS to find AnimationPlayer
								var fbx_stack = [fbx_instance]
								while fbx_stack.size() > 0:
									var node = fbx_stack.pop_front()
									if node is AnimationPlayer:
										var anim_list = node.get_animation_list()
										if anim_list.size() > 0:
											found_anim = node.get_animation(anim_list[0])
											break
									for c in node.get_children():
										fbx_stack.push_back(c)
							
							if found_anim:
								var anim_dup = found_anim.duplicate()
								anim_dup.loop = (a == "idle" or a == "walk")
								
								# RETARGETING
								if real_skeleton_path != "":
									var track_count = anim_dup.get_track_count()
									for i in range(track_count):
										var track_path = str(anim_dup.track_get_path(i))
										# Fix: FBX uses "mixamorigBone", Character uses "mixamorig_Bone"
										# Also fix the node path to point to the real skeleton
										
										var colon_index = track_path.find(":")
										if colon_index != -1:
											# Skip :
											var bone_part = track_path.substr(colon_index + 1)
											
											# Fix bone name mismatch
											if bone_part.begins_with("mixamorig") and \
											not bone_part.begins_with("mixamorig_"):
												bone_part = bone_part.replace("mixamorig", "mixamorig_")
											
											var new_path = str(real_skeleton_path) + ":" + bone_part
											anim_dup.track_set_path(i, new_path)
								
								if not anim_player.has_animation(a):
									anim_player.add_animation(a, anim_dup)
									print("DEBUG: Loaded animation ", a)

	# Apply appearance
	var id = int(name)
	var appearance = {}
	if NetworkManager.players.has(id):
		appearance = NetworkManager.players[id].get("appearance", {})
	elif name == "1" and not get_tree().network_peer:
		appearance = NetworkManager.my_appearance
		
	if appearance and not appearance.empty():
		# Find equipment script
		var equipment_script = null
		# Check if char_scene itself has the script
		if char_scene.get_script() and "Actor_Mesh_Equipment" in char_scene.get_script().resource_path:
			equipment_script = char_scene
		else:
			# Search children
			var stack = [char_scene]
			while stack:
				var node = stack.pop_back()
				if node.get_script() and "Actor_Mesh_Equipment" in node.get_script().resource_path:
					equipment_script = node
					break
				for c in node.get_children():
					stack.push_back(c)
		
		if equipment_script:
			print("DEBUG: Found equipment script, applying appearance: ", appearance)
			for slot in appearance:
				print("DEBUG: Applying slot: ", slot, " with asset: ", appearance[slot])
				equipment_script.change_asset(appearance[slot])
		else:
			print("ERROR: Could not find Actor_Mesh_Equipment script on character")

func _physics_process(delta):
	var is_master = false
	if get_tree().network_peer:
		is_master = is_network_master()
	else:
		is_master = (name == "1")

	if is_master:
		var input_dir = Vector2()
		# 2.5D Movement: Only Left/Right
		if Input.is_action_pressed("ui_left") or Input.is_action_pressed("mobile_left"):
			input_dir.x -= 1
		if Input.is_action_pressed("ui_right") or Input.is_action_pressed("mobile_right"):
			input_dir.x += 1
			
		var jump = Input.is_action_just_pressed("ui_select") or Input.is_action_just_pressed("mobile_jump")
		var attack = Input.is_action_just_pressed("ui_accept") or Input.is_action_just_pressed("mobile_punch") or Input.is_action_just_pressed("mobile_kick") or Input.is_action_just_pressed("mobile_special")
		var crouch = Input.is_action_pressed("ui_down") or Input.is_action_pressed("mobile_down")
		
		set_input(input_dir, attack, jump, crouch)
		
		# Facing Logic
		var opponent_node = find_opponent()
		if opponent_node:
			var target_pos = opponent_node.global_transform.origin
			target_pos.y = global_transform.origin.y
			look_at(target_pos, Vector3.UP)
			# Enforce 90 degree rotation constraints if needed, but look_at should work for 3D models
		
	process_movement(delta)


func _on_animation_finished(_anim_name):
	if state == State.ATTACK:
		if attack_buffered:
			print("DEBUG: Executing buffered attack")
			start_attack_sequence()
		else:
			state = State.IDLE
			can_attack = true
			if anim_player: anim_player.play("idle")
	elif state == State.HIT:
		state = State.IDLE
		if anim_player: anim_player.play("idle")

func process_movement(delta):
	# Apply gravity
	vel.y += delta * GRAVITY
	
	var hvel = vel
	hvel.y = 0
	
	# 2.5D: Zero out Z velocity
	hvel.z = 0
	
	var target = dir
	target *= MAX_SPEED
	
	# If crouching, stop movement
	if state == State.CROUCH:
		target = Vector3.ZERO
	
	var accel
	if dir.dot(hvel) > 0:
		accel = ACCEL
	else:
		accel = DEACCEL
	
	# If attacking, we have friction/drag on the lunge
	if state == State.ATTACK:
		accel = DEACCEL * 0.5
		target = Vector3.ZERO # Decelerate to stop
	
	hvel = hvel.linear_interpolate(target, accel * delta)
	vel.x = hvel.x
	vel.z = hvel.z
	
	vel = move_and_slide(vel, Vector3(0, 1, 0))
	
	if state != State.ATTACK and state != State.HIT:
		var h_speed = Vector2(vel.x, vel.z).length()
		if h_speed > 0.5:
			if state != State.MOVE:
				state = State.MOVE
				if anim_player: anim_player.play("walk")
			
			if Vector2(dir.x, dir.z).length() > 0.1:
				# Facing is now handled by look_at opponent
				pass
		else:
			if state != State.IDLE and state != State.CROUCH:
				state = State.IDLE
				if anim_player: anim_player.play("idle")

remote func update_state(p_pos, p_vel, p_rot):
	puppet_pos = p_pos
	puppet_vel = p_vel
	puppet_rot = p_rot

# For AI to control
func set_input(input_dir, attack, jump, crouch=false):
	dir = Vector3(input_dir.x, 0, 0).normalized() # Ignore Z input
	
	if crouch:
		if state != State.CROUCH and state != State.ATTACK and state != State.HIT:
			state = State.CROUCH
			# Play crouch anim if exists, else idle
			if anim_player: anim_player.play("idle") 
			# Optional: Reduce collision shape height here
	elif state == State.CROUCH:
		state = State.IDLE
		
	if jump and is_on_floor() and state != State.CROUCH:
		vel.y = JUMP_SPEED
	if attack:
		try_attack()

func find_opponent():
	var parent = get_parent()
	if parent:
		if name == "1":
			if parent.has_node("2"):
				return parent.get_node("2")
		elif name == "2":
			if parent.has_node("1"):
				return parent.get_node("1")
	return null

func try_attack():
	if state == State.HIT: return
	
	# If idle or moving, start combo
	if state != State.ATTACK:
		start_attack_sequence()
	# If already attacking, buffer the next input
	elif state == State.ATTACK:
		attack_buffered = true

func start_attack_sequence():
	state = State.ATTACK
	can_attack = false
	attack_buffered = false # Clear buffer on start
	last_attack_time = OS.get_ticks_msec() / 1000.0
	
	var anim_to_play = "punch"
	
	if combo_count == 0:
		anim_to_play = "punch"
		vel = transform.basis.z * LUNGE_SPEED
	elif combo_count == 1:
		anim_to_play = "punch2"
		vel = transform.basis.z * LUNGE_SPEED
	elif combo_count >= 2:
		anim_to_play = "kick"
		vel = transform.basis.z * LUNGE_SPEED * 1.5
		combo_count = -1
		
	combo_count += 1
	
	if anim_player:
		anim_player.play(anim_to_play, -1, 2.0)
		if get_tree().network_peer:
			rpc("play_attack_anim", anim_to_play)

remote func play_attack_anim(anim_name):
	if anim_player:
		anim_player.play(anim_name)
