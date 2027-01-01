# DEV ONLY, not shipped. Two-process test of Arrow Swap (debug stage). Host first, client about 3 s later:
#   dev/agent_test.sh script res://dev/arrow_swap_net_test.gd -- nosteam host
#   dev/agent_test.sh script res://dev/arrow_swap_net_test.gd -- nosteam client
# The host process only sets the Arrow Swap cooldown to 3 s on its copy of the client (so the test is short) and reports.
# The client buys Blink x3 + Arrow Swap, then checks: no arrow -> no move; lodged arrow swap; cooldown refusal; no snap-back;
# swap to a flying arrow; swap to an arrow lodged in the host's player; last_arrow cleared on death (client and host copy).
extends SceneTree

var role := ""
var f := 0
var t0 := 0
var phase := 0
var phase_t := 0
var w
var me
var blink
var swap
var buys := ["Blink", "Blink", "Blink", "ArrowSwap"]
var buy_i := 0
var before := Vector3.ZERO
var tip := Vector3.ZERO
var landed := Vector3.ZERO
var flat := Vector3.ZERO
var host_dead_frames := 0
var host_reported := false
var results := []

func _initialize():
	role = "host" if "host" in OS.get_cmdline_user_args() else "client"
	root.add_child(load("res://Scenes/World.tscn").instantiate())

func say(m: String):
	print("[aswap:%s] %s" % [role, m])

func check(name: String, ok: bool, detail: String):
	var line := "[CHECK] %s: %s %s" % [name, detail, "ok" if ok else "BAD"]
	results.append(line)
	say(line)

func now() -> int:
	return Time.get_ticks_msec()

func next(p: int):
	phase = p
	phase_t = now()

func elapsed() -> int:
	return now() - phase_t

func hdist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func basis_along(dir: Vector3) -> Basis:
	var y := dir.normalized()
	var ref := Vector3.RIGHT if abs(y.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var z := ref.cross(y).normalized()
	var x := y.cross(z)
	return Basis(x, y, z)

func fire(from: Vector3, dir: Vector3):
	me.bow.shot_counter += 1
	me.bow.rpc("fire", Transform3D(basis_along(dir), from), me.bow.shot_counter)

func swap_level() -> int:
	return me.skill_tree.arrow_swap_button.level

func arrow_tip(a) -> Vector3:
	return a.global_position + a.global_basis.y * a.tip_offset

func centre() -> Vector3:
	return blink.active_shape().global_position

func finish():
	say("---- summary ----")
	for r in results:
		say(r)
	quit()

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
		if w:
			for p in get_nodes_in_group("Players"):
				if p.name != "1":
					p.skill_tree.get_node("Skill_container/ArrowSwap").cooldown_by_level.assign([3.0, 3.0, 3.0])
					if p.is_dead:
						host_dead_frames += 1
						if host_dead_frames == 20 and not host_reported:
							host_reported = true
							check("host copy: last_arrow cleared on death", p.bow.last_arrow == null, "")
		if now() - t0 > 100000 and t0 > 0:
			say("timeout quit")
			finish()
		return false
	if w:
		me = w.get_node_or_null(str(root.multiplayer.get_unique_id()))
	if me == null or not me.is_physics_processing() or f < 200:
		return false
	blink = me.skill_tree.get_node("Skill_container/Blink")
	swap = me.skill_tree.get_node("Skill_container/ArrowSwap")
	match phase:
		0:
			if buy_i < buys.size():
				if elapsed() >= 300:
					w.request_buy.rpc_id(1, buys[buy_i])
					buy_i += 1
					phase_t = now()
			elif elapsed() >= 1200:
				next(1)
		1:
			if not me.on_floor:
				return false
			check("bought", swap_level() == 1 and "ArrowSwap" in w.my_slots, "level %d slots %s" % [swap_level(), w.my_slots])
			before = me.global_position
			swap.try_use(swap_level())
			next(2)
		2:
			if elapsed() < 500:
				return false
			check("no arrow: no move", me.global_position.distance_to(before) < 0.05, "moved %.2f m" % me.global_position.distance_to(before))
			flat = Vector3(-me.global_position.x, 0, -me.global_position.z).normalized()
			fire(me.global_position + flat * 8.0 + Vector3.UP * 3.0, flat * 0.3 + Vector3.DOWN)
			next(3)
		3:
			var a = me.bow.last_arrow
			if not is_instance_valid(a):
				say("no arrow object, abort")
				finish()
				return false
			if not (a.hit_something and a.freeze):
				if elapsed() > 4000:
					say("arrow never lodged, abort")
					finish()
				return false
			tip = arrow_tip(a)
			before = me.global_position
			swap.try_use(swap_level())
			next(4)
		4:
			if elapsed() < 600:
				return false
			check("lodged arrow swap: arrived at the arrow", hdist(me.global_position, tip) < 1.5 and before.distance_to(me.global_position) > 5.0,
				"horizontal %.2f m from the tip, moved %.2f m" % [hdist(me.global_position, tip), before.distance_to(me.global_position)])
			check("lodged arrow swap: not inside geometry", blink.is_free(me.global_position), "")
			landed = me.global_position
			swap.try_use(swap_level())
			next(5)
		5:
			if elapsed() < 400:
				return false
			check("refused during cooldown", hdist(me.global_position, landed) < 0.3, "moved %.2f m" % hdist(me.global_position, landed))
			next(6)
		6:
			if elapsed() < 2400:
				return false
			check("not snapped back after an honest swap", hdist(me.global_position, landed) < 1.0, "%.2f m from the landing" % hdist(me.global_position, landed))
			check("cooldown over on the owner", w.my_skill_ready("ArrowSwap"), "")
			flat = Vector3(-me.global_position.x, 0, -me.global_position.z).normalized()
			fire(me.global_position + Vector3.UP * 1.6, flat + Vector3.UP * 0.4)
			next(7)
		7:
			if elapsed() < 300:
				return false
			var a = me.bow.last_arrow
			if not is_instance_valid(a):
				say("no flying arrow, abort")
				finish()
				return false
			tip = arrow_tip(a)
			say("arrow in flight: hit_something %s" % a.hit_something)
			swap.try_use(swap_level())
			next(8)
		8:
			if elapsed() < 500:
				return false
			check("flying arrow swap: near where the arrow was at the key press", centre().distance_to(tip) < 2.5, "%.2f m" % centre().distance_to(tip))
			next(9)
		9:
			if elapsed() < 3500:
				return false
			var hp = w.get_node_or_null("1")
			if hp == null:
				say("no host player, abort")
				finish()
				return false
			fire(hp.global_position + Vector3.UP * 4.0, Vector3(0.03, -1, 0))
			next(10)
		10:
			if elapsed() < 1500:
				return false
			var hp = w.get_node("1")
			check("arrow killed the host player", hp.is_dead, "")
			before = me.global_position
			swap.try_use(swap_level())
			next(11)
		11:
			if elapsed() < 600:
				return false
			var hp = w.get_node("1")
			var d: float = centre().distance_to(hp.global_position + Vector3.UP)
			check("swap to an arrow lodged in a player", d < 4.5 and before.distance_to(me.global_position) > 1.0, "%.2f m from the victim, moved %.2f m" % [d, before.distance_to(me.global_position)])
			check("swap into a player: not inside geometry", blink.is_free(me.global_position), "")
			next(12)
		12:
			if elapsed() < 3500:
				return false
			me.is_dead = true
			next(13)
		13:
			if elapsed() < 500:
				return false
			check("client copy: last_arrow cleared on death", me.bow.last_arrow == null, "")
			before = me.global_position
			swap.request_swap.rpc_id(1)
			next(14)
		14:
			if elapsed() < 600:
				return false
			check("swap after death refused", me.global_position.distance_to(before) < 0.3, "moved %.2f m" % me.global_position.distance_to(before))
			finish()
	return false
