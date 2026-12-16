# DEV ONLY, not shipped. Headless smoke test: host, spawn player 1, aim, shoot, print results.
#   flatpak run org.godotengine.Godot --headless --path . -s res://dev/smoke_host_shoot.gd
extends SceneTree
var f := 0
func _initialize():
	var w = load("res://Scenes/World.tscn").instantiate()
	root.add_child(w)
func _process(_d):
	f += 1
	var nm = root.get_node("NetworkManager")
	if f == 5:
		nm._on_host_game_pressed()
	if f == 60:
		var p = root.get_node_or_null("World/1")
		print("PLAYER: ", p, " pos=", p.position if p else "-")
		if p:
			p.aiming = true
			p.updateAim("1", true)
			p.shooting = true
			p.shoot_arrow()
	if f == 200:
		var p = root.get_node_or_null("World/1")
		print("ARROWS: ", root.find_children("*", "RigidBody3D", true, false).map(func(a): return str(a.get_parent().name)), " score=", p.score if p else -1)
		quit()
	return false
