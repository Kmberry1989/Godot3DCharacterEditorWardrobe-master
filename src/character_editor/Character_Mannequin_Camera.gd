extends Camera

########################################
### Camera responsible for the spin animations that focuses a bodypart in the character editor
### Also handles manual orbit control (Mouse/Touch)

onready var animate : AnimationPlayer = $AnimationPlayer

var current_bodypart : String = "default"
var in_transition : bool = false

signal camera_spin_finished

# --- Manual Control Variables ---
export var rotation_speed : float = 0.5
export var zoom_speed : float = 0.5
export var min_zoom : float = 1.0
export var max_zoom : float = 4.0
export var pivot_point : Vector3 = Vector3(0, 1.0, 0) # Center of character

var _camera_rotation : Vector2 = Vector2() # x = yaw, y = pitch
var _camera_distance : float = 2.5

var _touch_points : Dictionary = {}
var _start_pinch_dist : float = 0.0
var _start_zoom : float = 0.0

func _ready():
	# Initialize rotation/distance from current transform
	_update_internal_transform_from_current()

func _update_internal_transform_from_current():
	var offset = global_transform.origin - pivot_point
	_camera_distance = offset.length()
	
	# Calculate yaw (Y-axis rotation) and pitch (X-axis rotation)
	# We look at the pivot, so the camera's forward is -offset.normalized()
	var forward = -offset.normalized()
	
	# Yaw: atan2 of x and z
	_camera_rotation.x = atan2(forward.x, forward.z)
	
	# Pitch: asin of y (clamped to avoid errors)
	_camera_rotation.y = asin(clamp(forward.y, -1.0, 1.0))

func _process(_delta):
	if in_transition:
		# If animation is playing, just sync our internal state so when it stops, we resume correctly
		_update_internal_transform_from_current()
		return
		
	_update_transform()

func _update_transform():
	# Convert spherical to cartesian
	# Yaw (x) rotates around Y axis
	# Pitch (y) rotates around X axis
	
	var rot = Basis()
	rot = rot.rotated(Vector3(0, 1, 0), _camera_rotation.x)
	rot = rot.rotated(rot.x, _camera_rotation.y) # Rotate around local X
	
	var offset = Vector3(0, 0, _camera_distance)
	offset = rot.xform(offset)
	
	global_transform.origin = pivot_point + offset
	look_at(pivot_point, Vector3.UP)

func _input(event):
	if in_transition:
		return

	# --- Mouse Control ---
	if event is InputEventMouseButton:
		if event.button_index == BUTTON_WHEEL_UP:
			_zoom(-zoom_speed * 0.5)
		elif event.button_index == BUTTON_WHEEL_DOWN:
			_zoom(zoom_speed * 0.5)
			
	elif event is InputEventMouseMotion:
		if Input.is_mouse_button_pressed(BUTTON_RIGHT) or Input.is_mouse_button_pressed(BUTTON_LEFT):
			_rotate(event.relative)

	# --- Touch Control ---
	elif event is InputEventScreenTouch:
		if event.pressed:
			_touch_points[event.index] = event.position
		else:
			_touch_points.erase(event.index)
			
		if _touch_points.size() == 2:
			# Start pinch
			var points = _touch_points.values()
			_start_pinch_dist = points[0].distance_to(points[1])
			_start_zoom = _camera_distance

	elif event is InputEventScreenDrag:
		_touch_points[event.index] = event.position
		
		if _touch_points.size() == 1:
			# Single touch drag -> Rotate
			_rotate(event.relative)
			
		elif _touch_points.size() == 2:
			# Two touch pinch -> Zoom
			var points = _touch_points.values()
			var current_dist = points[0].distance_to(points[1])
			var zoom_factor = _start_pinch_dist / current_dist
			_camera_distance = clamp(_start_zoom * zoom_factor, min_zoom, max_zoom)

func _rotate(relative : Vector2):
	_camera_rotation.x -= relative.x * rotation_speed * 0.01
	_camera_rotation.y += relative.y * rotation_speed * 0.01
	
	# Clamp pitch to avoid flipping
	_camera_rotation.y = clamp(_camera_rotation.y, -1.2, 1.2)

func _zoom(amount : float):
	_camera_distance = clamp(_camera_distance + amount, min_zoom, max_zoom)

# --- Existing Animation Logic ---

func move_closeup_to(bodypart) -> void:
	
	### handles camera spinning to the selected bodypart
	### animations follow the naming pattern
	### CURRENTBODYPART_to_NEWBODYPART
	
	if in_transition:
		return
	
	in_transition = true
	
	var next_animation_name : String

	if ( current_bodypart == bodypart ):
		### if we clicked the same category button again we move the camera back to the default position
		next_animation_name = "%s_to_%s" % [current_bodypart, "default"]
		current_bodypart = "default"
		
	else:
		### if we clicked a new category we spin the camera from the current to the new bodypart
		next_animation_name = "%s_to_%s" % [current_bodypart, bodypart]
		current_bodypart = bodypart		

	### play the animation and wait until it has finished
	if animate.has_animation(next_animation_name):
		animate.play(next_animation_name)
		yield(animate, "animation_finished")
	else:
		# Fallback if animation doesn't exist (e.g. for new body parts)
		print("Animation not found: ", next_animation_name)
		yield(get_tree(), "idle_frame")
	
	### camera spinning is finished, allow for new camera spins and tell everyone interested that we are dizzy now
	in_transition = false
	
	# Sync manual control to new position
	_update_internal_transform_from_current()
	
	emit_signal("camera_spin_finished")
