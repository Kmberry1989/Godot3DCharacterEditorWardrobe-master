extends Node

signal player_list_changed
signal connection_failed
signal connection_succeeded
signal game_ended
signal game_error(what)

# Default game port
const DEFAULT_PORT = 10567

# Max number of players
const MAX_PEERS = 12

var peer = null

# Name for my player
var player_name = "The Warrior"

# Players dict (id -> info)
var players = {}

var players_ready = []
var my_appearance = {}

### dictionary that holds all asset_id's and their resource loading paths
var mesh_library : Dictionary = {
	"kyle_armaniglasses" : {"slot" : "hair", "path" : "res://assets/meshes/kyle_armaniglasses.glb"},
	"kyle_greenjersey" : {"slot" : "torso", "path" : "res://assets/meshes/kyle_greenjersey.glb"},
	"kyle_greyshorts" : {"slot" : "legs", "path" : "res://assets/meshes/kyle_greyshorts.glb"},
	"kyle_levisjacket" : {"slot" : "torso", "path" : "res://assets/meshes/kyle_levisjacket.glb"},
	"kyle_redheydudes" : {"slot" : "feet", "path" : "res://assets/meshes/kyle_redheydudes.glb"},
	"kyle_skechers" : {"slot" : "feet", "path" : "res://assets/meshes/kyle_skechers.glb"},
	"kyle_whitejersey" : {"slot" : "torso", "path" : "res://assets/meshes/kyle_whitejersey.glb"},
	"kyle_wolverinetshirt" : {"slot" : "torso", "path" : "res://assets/meshes/kyle_wolverinetshirt.glb"},
	"kyle_hat" : {"slot" : "hair", "path" : "res://assets/meshes/kyle_hat.glb", "rotation": Vector3(0, 180, 0)},
	"kyle_limetee" : {"slot" : "torso", "path" : "res://assets/meshes/kyle_limetee.glb", "rotation": Vector3(0, 180, 0)},
	"kyle_hoodie" : {"slot" : "torso", "path" : "res://assets/meshes/kyle_hoodie.glb", "rotation": Vector3(0, 180, 0)},
	"none_hair" : {"slot" : "hair", "path" : "none"},
	"none_torso" : {"slot" : "torso", "path" : "none"},
	"none_legs" : {"slot" : "legs", "path" : "none"},
	"none_feet" : {"slot" : "feet", "path" : "none"}
}

func _ready():
	get_tree().connect("network_peer_connected", self, "_player_connected")
	get_tree().connect("network_peer_disconnected", self, "_player_disconnected")
	get_tree().connect("connected_to_server", self, "_connected_ok")
	get_tree().connect("connection_failed", self, "_connected_fail")
	get_tree().connect("server_disconnected", self, "_server_disconnected")

func host_game(new_player_name):
	player_name = new_player_name
	peer = NetworkedMultiplayerENet.new()
	peer.create_server(DEFAULT_PORT, MAX_PEERS)
	get_tree().set_network_peer(peer)
	
	# Register myself
	register_player(get_tree().get_network_unique_id(), player_name)
	
	print("Hosting game on port " + str(DEFAULT_PORT))

func join_game(ip, new_player_name):
	player_name = new_player_name
	peer = NetworkedMultiplayerENet.new()
	peer.create_client(ip, DEFAULT_PORT)
	get_tree().set_network_peer(peer)
	
	print("Joining game at " + ip)

func _player_connected(id):
	# Someone connected, request their info
	print("Player connected: " + str(id))

func _player_disconnected(id):
	print("Player disconnected: " + str(id))
	if has_node("/root/Game"): # Game is in progress
		if get_tree().is_network_server():
			emit_signal("game_error", "Player " + players[id].name + " disconnected")
			end_game()
	
	unregister_player(id)

func _connected_ok():
	# We just connected to a server
	print("Connected to server successfully")
	emit_signal("connection_succeeded")
	
	# Send our info to the server (and they will broadcast it)
	rpc_id(1, "register_player", get_tree().get_network_unique_id(), player_name)

func _server_disconnected():
	emit_signal("game_error", "Server disconnected")
	end_game()

func _connected_fail():
	get_tree().set_network_peer(null) # Remove peer
	emit_signal("connection_failed")

remote func register_player(id, name):
	if get_tree().is_network_server():
		# If we are the server, let everyone know about the new player
		rpc("register_player", id, name)
		
		# And send the new player about the existing players
		for p_id in players:
			rpc_id(id, "register_player", p_id, players[p_id].name)
	
	print("Registering player: " + str(id) + " - " + name)
	var appearance = {}
	
	var my_id = 1
	if get_tree().network_peer:
		my_id = get_tree().get_network_unique_id()
		
	if id == my_id:
		appearance = my_appearance
		
	players[id] = { "name": name, "appearance": appearance }
	emit_signal("player_list_changed")

func update_player_appearance(appearance_data):
	print("DEBUG: NetworkManager updating appearance: ", appearance_data)
	my_appearance = appearance_data
	
	var id = 1 # Default to 1 for single player
	if get_tree().network_peer:
		id = get_tree().get_network_unique_id()
		
	if players.has(id):
		players[id]["appearance"] = appearance_data
	
	# If we are connected, we should probably RPC this to others, 
	# but for now let's just store it locally for the transition from Editor to Game

func unregister_player(id):
	players.erase(id)
	emit_signal("player_list_changed")

remote func pre_start_game(spawn_points):
	# Change scene
	var game = load("res://src/game/Game.tscn").instance()
	get_tree().get_root().add_child(game)
	get_tree().get_root().get_node("Lobby").hide()
	
	var player_scene = load("res://src/game/Player.tscn")
	
	for p_id in spawn_points:
		var spawn_pos = spawn_points[p_id]
		var player = player_scene.instance()
		player.set_name(str(p_id)) # Use network ID as node name
		player.set_network_master(p_id) # Set master
		player.translation = spawn_pos
		player.player_name = players[p_id].name
		game.get_node("Players").add_child(player)
	
	if not get_tree().is_network_server():
		# Tell server we are ready
		rpc_id(1, "ready_to_start", get_tree().get_network_unique_id())

remote func ready_to_start(id):
	assert(get_tree().is_network_server())
	
	if not id in players_ready:
		players_ready.append(id)
	
	if players_ready.size() == players.size():
		rpc("post_start_game")

remote func post_start_game():
	get_tree().set_pause(false) # Unpause and start the game!

func end_game():
	if has_node("/root/Game"):
		get_node("/root/Game").queue_free()
	
	get_node("/root/Lobby").show()
	get_tree().set_network_peer(null)
	peer = null
	players.clear()
	players_ready.clear()
	emit_signal("game_ended")

# --- Single Player / AI ---
func start_single_player_game():
	# Mock a single player game
	players[1] = {"name": player_name, "appearance": my_appearance}
	players[2] = {"name": "CPU Opponent", "appearance": {}}
	
	var game = load("res://src/game/Game.tscn").instance()
	get_tree().get_root().add_child(game)
	
	# Spawn Player
	var player_scene = load("res://src/game/Player.tscn")
	var player = player_scene.instance()
	player.name = "1"
	player.set_network_master(1)
	player.translation = Vector3(-2, 0, 0)
	player.player_name = player_name
	game.get_node("Players").add_child(player)
	
	# Spawn CPU
	var cpu = player_scene.instance()
	cpu.name = "2"
	cpu.set_network_master(1) # Controlled by host (us)
	cpu.translation = Vector3(2, 0, 0)
	cpu.player_name = "CPU Opponent"
	# Add AI Controller
	var ai_controller = load("res://src/ai/AIController.gd").new()
	cpu.add_child(ai_controller)
	game.get_node("Players").add_child(cpu)
