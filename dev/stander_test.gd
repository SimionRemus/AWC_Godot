# DEV ONLY, not shipped. Headless check of the "stander launched when the player under them teleports" bug.
# Host player 1 lands on top of a (remote, non-simulated) player 2 high above the map, then player 2 is teleported
# 40 m sideways in one frame (what respawn_timer does). A launch shows up as a large horizontal speed on player 1.
#   <godot> --headless --path . -s res://dev/stander_test.gd -- nosteam        (current collision settings)
#   <godot> --headless --path . -s res://dev/stander_test.gd -- nosteam old    (control: layer 255, all platform layers)
# Phases are counted in physics ticks, not rendered frames (headless renders much faster than real time).
extends SceneTree
var f := 0
var pf0 := -1
var p1
var p2
var max_h := 0.0
var done_check := false
var done_tp := false
var last_dbg := -1
func _initialize():
	var w = load("res://Scenes/World.tscn").instantiate()
	root.add_child(w)
func _process(_d):
	f += 1
	var nm = root.get_node("NetworkManager")
	var old = OS.get_cmdline_user_args().has("old")
	if f == 5:
		nm.host_local()
	if f == 60:
		p1 = root.get_node_or_null("World/1")
		pf0 = Engine.get_physics_frames()
		p2 = load("res://Scenes/player.tscn").instantiate()
		p2.name = "2"
		root.get_node("World").add_child(p2, true)
		if old:
			for p in [p1, p2]:
				p.collision_layer = 255
				p.collision_mask = 255
				p.platform_floor_layers = 4294967295
				p.platform_wall_layers = 4294967295
		p2.position = Vector3(0, 40, 0)
		p1.position = Vector3(0, 44, 0)
		p1.velocity = Vector3.ZERO
		print("mode=", "old" if old else "new", " p1 layer/mask=", p1.collision_layer, "/", p1.collision_mask, " floor_layers=", p1.platform_floor_layers)
	if pf0 < 0:
		return false
	var pf := Engine.get_physics_frames() - pf0
	if pf % 20 == 0 and pf <= 120 and pf != last_dbg:
		last_dbg = pf
		print("dbg pf=", pf, " p1.y=", snappedf(p1.position.y, 0.01), " vy=", snappedf(p1.velocity.y, 0.01), " floor=", p1.is_on_floor(), " phys=", p1.is_physics_processing(), " p2.y=", p2.position.y)
	if pf >= 120 and not done_check:
		done_check = true
		var c = p1.get_last_slide_collision()
		print("standing: floor=", p1.is_on_floor(), " collider=", c.get_collider().name if c else "none", " p1.y=", snappedf(p1.position.y, 0.01), " p2.y=", p2.position.y)
	if pf >= 121 and not done_tp:
		done_tp = true
		p2.position += Vector3(40, 0, 0)
		if OS.get_cmdline_user_args().has("jump"):
			p1.velocity.y = 4.0 # stander leaves the platform in the very tick it is teleported
	if done_tp and pf < 181:
		max_h = max(max_h, Vector2(p1.velocity.x, p1.velocity.z).length())
	if pf >= 181:
		print("RESULT max horizontal speed of p1 after teleport: ", snappedf(max_h, 0.01), " m/s -> ", "LAUNCHED" if max_h > 15.0 else "ok", " p1.x=", snappedf(p1.position.x, 0.1))
		quit()
	return false
