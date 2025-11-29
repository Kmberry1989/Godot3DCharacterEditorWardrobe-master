extends Control

onready var name_edit = $VBoxContainer/NameEdit
onready var ip_edit = $VBoxContainer/IPEdit
onready var status_label = $VBoxContainer/StatusLabel

func _ready():
	get_node("/root/NetworkManager").connect("connection_failed", self, "_on_connection_failed")
	get_node("/root/NetworkManager").connect("connection_succeeded", self, 
			"_on_connection_succeeded")
	get_node("/root/NetworkManager").connect("player_list_changed", self, "refresh_lobby")
	get_node("/root/NetworkManager").connect("game_ended", self, "_on_game_ended")
	get_node("/root/NetworkManager").connect("game_error", self, "_on_game_error")

func _on_host_button_pressed():
	if name_edit.text == "":
		status_label.text = "Invalid name!"
		return
	
	get_node("/root/NetworkManager").host_game(name_edit.text)
	status_label.text = "Hosting..."
	_hide_menu()

func _on_join_button_pressed():
	if name_edit.text == "":
		status_label.text = "Invalid name!"
		return
	if ip_edit.text == "":
		status_label.text = "Invalid IP!"
		return
		
	get_node("/root/NetworkManager").join_game(ip_edit.text, name_edit.text)
	status_label.text = "Connecting..."
	_hide_menu()

func _on_single_player_button_pressed():
	if name_edit.text == "":
		status_label.text = "Invalid name!"
		return
		
	get_node("/root/NetworkManager").player_name = name_edit.text
	get_node("/root/NetworkManager").start_single_player_game()
	_hide_menu()

func _on_connection_failed():
	status_label.text = "Connection failed."
	_show_menu()

func _on_connection_succeeded():
	status_label.text = "Connected!"

func _on_game_ended():
	_show_menu()
	status_label.text = "Game ended."

func _on_game_error(errtxt):
	_show_menu()
	status_label.text = errtxt

func refresh_lobby():
	var players = get_node("/root/NetworkManager").players
	status_label.text = "Players: " + str(players.size())

func _hide_menu():
	$VBoxContainer.hide()

func _show_menu():
	$VBoxContainer.show()
