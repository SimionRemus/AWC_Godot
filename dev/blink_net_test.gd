# DEV ONLY, not shipped. Two-process test of Blink host validation and cooldown (debug stage).
# Run (host first, client about 3 s later):
#   <godot> --headless --path . -s res://dev/blink_net_test.gd -- nosteam host
#   <godot> --headless --path . -s res://dev/blink_net_test.gd -- nosteam client
# The client buys Blink, blinks (must stay, no snap-back), presses again during the cooldown (must not move),
# blinks again after the cooldown, then fakes a 30 m teleport with a forged blink_used RPC (host must snap it back).
extends SceneTree

var role := ""
var f := 0
var t0 := 0
var phase := 0
var phase_t := 0
var w
var me
var blink
var landed := Vector3.ZERO
var before := Vector3.ZERO

func _initialize():
	role = "host" if "host" in OS.get_cmdline_user_args() else "client"
	root.add_child(load("res://Scenes/World.tscn").instantiate())

func say(m: String):
	print("[bnet:%s] %s" % [role, m])

func check(name: String, ok: bool, detail: String):
	say("[CHECK] %s: %s %s" % [name, detail, "ok" if ok else "BAD"])

func now() -> int:
	return Time.get_ticks_msec()

func next(p: int):
	phase = p
	phase_t = now()

func elapsed() -> int:
	return now() - phase_t

# turn the player until a horizon blink has a valid destination
func aim_somewhere() -> bool:
	me.get_node("Head").rotation = Vector3.ZERO
	for yaw in range(0, 360, 30):
		me.rotation = Vector3(0, deg_to_rad(yaw), 0)
		if blink.find_destination(blink_level()) != Vector3.INF:
			return true
	return false

func blink_level() -> int:
	return me.skill_tree.blink_button.level

func _process(_d):
	f += 1
	var nm = root.get_node("NetworkManager")
	if f == 5:
		if role == "host":
			nm.host_local()
		else:
			nm.join_local("127.0.0.1")
		t0 = now()
	w = root.get_node_or_null("World")
	if role == "host":
		if now() - t0 > 45000 and t0 > 0:
			say("timeout quit")
			quit()
		return false
	if w:
		me = w.get_node_or_null(str(root.multiplayer.get_unique_id()))
	if me == null or not me.is_physics_processing() or f < 200:
		return false
	blink = me.skill_tree.get_node("Skill_container/Blink")
	match phase:
		0:
			w.request_buy.rpc_id(1, "Blink")
			next(1)
		1:
			if elapsed() < 1500:
				return false
			check("bought", blink_level() == 1 and "Blink" in w.my_slots, "level %d slots %s" % [blink_level(), w.my_slots])
			if not aim_somewhere():
				say("no blink destination found, abort")
				quit()
			before = me.global_position
			blink.try_use(blink_level())
			landed = me.global_position
			say("blink 1 from %s to %s (%.2f m)" % [before, landed, before.distance_to(landed)])
			next(2)
		2:
			if elapsed() < 300:
				return false
			# during the cooldown: a second press must not move the player
			var p: Vector3 = me.global_position
			blink.try_use(blink_level())
			check("refused during cooldown", me.global_position.distance_to(p) < 0.01, "moved %.2f m" % me.global_position.distance_to(p))
			next(3)
		3:
			if elapsed() < 2700:
				return false
			# 3 s after the blink: host check ran at least twice; position must be near the landing spot (it may have fallen)
			var hd: float = Vector2(me.global_position.x - landed.x, me.global_position.z - landed.z).length()
			check("not snapped back after an honest blink", hd < 1.0, "horizontal offset from landing %.2f m, from start %.2f m" % [hd, Vector2(me.global_position.x - before.x, me.global_position.z - before.z).length()])
			next(4)
		4:
			if elapsed() < 3000:
				return false
			# cooldown 5 s is over now (6 s since blink 1)
			check("cooldown over on the owner", w.my_skill_ready("Blink"), "ready %s" % w.my_skill_ready("Blink"))
			aim_somewhere()
			before = me.global_position
			blink.try_use(blink_level())
			landed = me.global_position
			check("second blink after cooldown moved", before.distance_to(landed) > 0.5, "%.2f m" % before.distance_to(landed))
			next(5)
		5:
			if elapsed() < 6000:
				return false
			# forged cheat: teleport 30 m and claim it was a blink
			before = me.global_position
			var fake: Vector3 = before + Vector3(30, 0, 0)
			me.global_position = fake
			blink.blink_used.rpc_id(1, before, fake)
			say("cheat: teleported 30 m from %s" % before)
			next(6)
		6:
			if elapsed() < 2500:
				return false
			var d: float = Vector2(me.global_position.x - before.x, me.global_position.z - before.z).length()
			check("forged 30 m blink snapped back", d < 3.0, "horizontal distance to the pre-cheat spot %.2f m" % d)
			say("done")
			quit()
	return false
