extends Spatial

func _ready():
	# Add mobile controls
	var mobile_controls = load("res://gui/controls/MobileControls.tscn").instance()
	add_child(mobile_controls)
