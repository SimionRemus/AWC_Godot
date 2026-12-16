# DEV ONLY, not shipped. Hosts a game, puts a camera in front of player 1 and saves a screenshot.
# Run (needs a display, not --headless):
#   ~/Applications/Godot-4.7.2/Godot_v4.7.2-stable_linux.x86_64 --path . --resolution 960x720 -s res://dev/screenshot_player.gd -- /tmp/out.png
extends SceneTree
var f := 0
func _initialize():
	root.add_child(load("res://Scenes/World.tscn").instantiate())
func _process(d):
	f += 1
	if f == 5:
		root.get_node("NetworkManager").host_local()
	if f == 120:
		var p = root.get_node("World/1")
		p.get_node("Head/Camera3D").current = false
		var cam = Camera3D.new()
		root.get_node("World").add_child(cam)
		cam.global_position = p.global_position + p.global_transform.basis * Vector3(0, 1.4, -3.0)
		cam.look_at(p.global_position + Vector3(0, 1.0, 0))
		cam.current = true
		root.get_node("World/UI").visible = false
	if f == 130:
		var ak: MeshInstance3D = root.get_node("World/1/Archer_packed/Armature/GeneralSkeleton/Akai")
	if f == 200:
		var out = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp/awc_shot.png"
		root.get_texture().get_image().save_png(out)
		print("saved ", out)
		quit()
	return false
