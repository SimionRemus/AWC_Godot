# DEV ONLY, not shipped. Join/leave stress test for the "joiner flies off at km/s after spawn" bug.
# Needs the TEMP "nosteam" skip in NetworkManager._ready. Start the host first, then the client:
#   ~/Applications/Godot-4.7.2/Godot_v4.7.2-stable_linux.x86_64 --headless --path . -s res://dev/spawn_stress.gd -- nosteam host
#   ~/Applications/Godot-4.7.2/Godot_v4.7.2-stable_linux.x86_64 --headless --path . -s res://dev/spawn_stress.gd -- nosteam client runs=300
# The client joins 127.0.0.1, watches its own player for WATCH_FRAMES physics frames, leaves, rejoins. One [RUN] line per join.
extends SceneTree

const WATCH_FRAMES := 120
const BAD_SPEED := 50.0
var role := ""
var runs := 300
var run := 0
var bad := 0
var state := "start"
var wait := 0
var watched := 0
var max_speed := 0.0
var max_v := Vector3.ZERO
var start_pos := Vector3.ZERO
var me: Node = null
var host_quit_s := 3600.0
var fix := false
var fix_layer := false
var fix_wait := false

func _initialize():
	var args := OS.get_cmdline_user_args()
	role = "host" if args.has("host") else "client"
	fix = args.has("fix") # test only: Player platform_on_leave = Do Nothing
	fix_layer = args.has("fix_layer") # test only: players on layer 2, excluded from platform layers
	fix_wait = args.has("fix_wait") # test only: no player physics before set_spawn
	for a in args:
		if a.begins_with("runs="):
			runs = int(a.substr(5))
		if a.begins_with("quit="):
			host_quit_s = float(a.substr(5))
	root.add_child(load("res://Scenes/World.tscn").instantiate())
	physics_frame.connect(_on_physics_frame)

func nm():
	return root.get_node("NetworkManager")

func own_player():
	var id := str(root.multiplayer.get_unique_id())
	var w = root.get_node_or_null("World")
	if w == null:
		return null
	var p = w.get_node_or_null(id)
	if p and p.is_multiplayer_authority():
		return p
	return null

func _on_physics_frame():
	if fix:
		for p in get_nodes_in_group("Players"):
			p.platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_DO_NOTHING
	if fix_layer:
		# players on their own layer 2, and layer 2 does not count as a moving platform
		for p in get_nodes_in_group("Players"):
			p.collision_layer = 2
			p.platform_floor_layers = 0xFFFFFFFF & ~2
			p.platform_wall_layers = 0
	if fix_wait and role == "client":
		# own player runs no physics until set_spawn has moved it
		var o = own_player()
		if o:
			o.set_physics_process(o.spawn_debug_frames > 0 or o.position.distance_to(Vector3.ZERO) > 1.0 or state == "watch")
	if role == "host":
		if state == "start":
			wait += 1
			if wait == 5:
				nm().host_local()
				state = "hosting"
				print("[stress] host up")
		if Time.get_ticks_msec() / 1000.0 > host_quit_s:
			quit()
		return
	match state:
		"start":
			wait += 1
			if wait >= 30:
				join()
		"wait_player":
			wait += 1
			me = own_player()
			if me:
				for p in get_nodes_in_group("Players"):
					print("[RUN ", run, "] at first sight: player ", p.name, " pos ", p.position, " floor ", p.is_on_floor())
				state = "wait_spawn"
				start_pos = me.position
				wait = 0
			elif wait > 300:
				print("[RUN ", run, "] NOPLAYER after 5 s")
				leave()
		"wait_spawn":
			# set_spawn moves the player away from where the spawner placed it
			wait += 1
			if not is_instance_valid(me):
				print("[RUN ", run, "] player freed")
				leave()
			elif me.spawn_debug_frames > 0 or me.position.distance_to(start_pos) > 1.0:
				for p in get_nodes_in_group("Players"):
					print("[RUN ", run, "] at set_spawn: player ", p.name, " pos ", p.position, " floor ", p.is_on_floor())
				if me.get_slide_collision_count() > 0:
					print("[RUN ", run, "] last floor collider before teleport: ", me.get_last_slide_collision().get_collider())
				state = "watch"
				watched = 0
				max_speed = 0.0
				max_v = Vector3.ZERO
			elif wait > 300:
				print("[RUN ", run, "] NOSPAWN after 5 s pos ", me.position)
				leave()
		"watch":
			if not is_instance_valid(me):
				print("[RUN ", run, "] player freed during watch")
				leave()
				return
			var s: float = me.velocity.length()
			if s > max_speed:
				max_speed = s
				max_v = me.velocity
			watched += 1
			if watched >= WATCH_FRAMES:
				# also bad if the player ended outside the 50 m debug floor or below it
				var inside: bool = abs(me.position.x) < 25.0 and abs(me.position.z) < 25.0 and me.position.y > -1.0
				var ok: bool = max_speed < BAD_SPEED and inside
				if not ok:
					bad += 1
				print("[RUN ", run, "] ", "ok " if ok else "BAD ", "max_speed ", snappedf(max_speed, 0.01), " max_v ", max_v, " pos ", me.position, " floor ", me.is_on_floor(), " bad_total ", bad)
				leave()
		"gap":
			wait += 1
			if wait >= 20:
				if run >= runs:
					print("[stress] done, runs ", run, " bad ", bad)
					quit()
				else:
					join()

func join():
	run += 1
	nm().join_local("127.0.0.1")
	state = "wait_player"
	wait = 0
	me = null

func leave():
	var mp = root.multiplayer.multiplayer_peer
	root.multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if mp:
		mp.close()
	nm().peer = ENetMultiplayerPeer.new()
	for p in get_nodes_in_group("Players"):
		p.queue_free()
	state = "gap"
	wait = 0
