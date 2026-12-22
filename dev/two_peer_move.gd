# DEV ONLY, not shipped. Two-process network test. Start the host first, then the client (separate terminals):
#   ~/Applications/Godot-4.7.2/Godot_v4.7.2-stable_linux.x86_64 --headless --path . -s res://dev/two_peer_move.gd -- host
#   ~/Applications/Godot-4.7.2/Godot_v4.7.2-stable_linux.x86_64 --headless --path . -s res://dev/two_peer_move.gd -- client
# The client joins 127.0.0.1, holds Forward after ~14 s wall clock and both print player positions.
extends SceneTree
var f := 0
var role := ""
var done := false
var last_log := 0.0
var pressed := false
func _initialize():
	role = "host" if OS.get_cmdline_user_args().has("host") else "client"
	root.add_child(load("res://Scenes/World.tscn").instantiate())
func dump(label):
	for c in root.get_node("World").get_children():
		if c is CharacterBody3D:
			print("[", role, "] ", label, " player ", c.name, " auth=", c.is_multiplayer_authority(), " pos=", c.position, " vel=", c.velocity, " floor=", c.is_on_floor(), " paused=", c.paused, " disable_mv=", c.disable_movement, " aiming=", c.bow.aiming, " pause_mouse=", c.pause_mouse_movement, " dir=", c.movement.direction, " cspeed=", c.movement.currentSpeed, " phys=", c.is_physics_processing(), " fwd=", Input.is_action_pressed("Forward"), " ray=", c.crouch_raycast, " collLayer=", c.collision_layer, " shape_dis=", c.movement.collShape.disabled, " crouchshape_dis=", c.movement.collShapeCrouch.disabled, " gravity=", c.movement.gravity)
func _process(d):
	f += 1
	var t = Time.get_ticks_msec() / 1000.0
	var nm = root.get_node("NetworkManager")
	if role == "host" and f == 5: nm.host_local()
	if role == "client" and f == 60: nm.join_local("127.0.0.1")
	var start = 24.0 if role == "client" else 0.0
	if role == "client" and t > 14.0 and not pressed:
		pressed = true
		Input.action_press("Forward")
		print("[client] pressed Forward")
	if role == "client" and pressed and f % 30 == 0:
		for c in root.get_node("World").get_children():
			if c is CharacterBody3D and c.is_multiplayer_authority():
				var cols = []
				for i in c.get_slide_collision_count():
					var k = c.get_slide_collision(i)
					cols.append(str(k.get_collider().get_path() if k.get_collider() is Node else k.get_collider()) + " n=" + str(k.get_normal()))
				print("[client] COL pos=", c.position, " real=", c.get_real_velocity(), " cols=", cols)
	if t - last_log > 3.0 and t > 12.0:
		last_log = t
		dump("t=%.0f" % t)
	if not done and t > (30.0 if role == "host" else 24.0):
		done = true
		quit()
	return false
