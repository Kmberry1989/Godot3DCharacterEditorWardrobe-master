extends Node

# Basic AI Controller
# Simulates input for the character

var character # The character node this controller is attached to
var opponent # The target to attack

var timer = 0.0
var state = "IDLE" # IDLE, CHASE, ATTACK, RETREAT

func _ready():
	character = get_parent()
	# Find opponent
	yield(get_tree(), "idle_frame")
	find_opponent()

func find_opponent():
	var players_node = character.get_parent()
	for child in players_node.get_children():
		if child != character:
			opponent = child
			break

func _process(delta):
	if not character or not opponent:
		return
		
	timer -= delta
	if timer <= 0:
		decide_state()
		timer = rand_range(0.5, 1.5) # Reaction time
	
	execute_state(delta)

func decide_state():
	var dist = character.global_transform.origin.distance_to(opponent.global_transform.origin)
	
	if dist < 1.5:
		if randf() < 0.7:
			state = "ATTACK"
		else:
			state = "RETREAT"
	elif dist < 10.0:
		state = "CHASE"
	else:
		state = "IDLE"

func execute_state(_delta):
	var input_dir = Vector2.ZERO
	var attack = false
	var jump = false
	
	match state:
		"CHASE":
			var dir = (opponent.global_transform.origin - 
					character.global_transform.origin).normalized()
			input_dir = Vector2(dir.x, dir.z)
		"RETREAT":
			var dir = (character.global_transform.origin - 
					opponent.global_transform.origin).normalized()
			input_dir = Vector2(dir.x, dir.z)
		"ATTACK":
			var dir = (opponent.global_transform.origin - 
					character.global_transform.origin).normalized()
			input_dir = Vector2(dir.x, dir.z) # Face opponent
			attack = true
		"IDLE":
			input_dir = Vector2.ZERO
	
	# Send input to character
	# Assuming character has a method to receive input or we simulate actions
	if character.has_method("set_input"):
		character.set_input(input_dir, attack, jump)
