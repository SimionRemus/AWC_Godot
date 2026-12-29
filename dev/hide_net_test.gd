# DEV ONLY, not shipped. Two-process test of Hide (host-validated start, host-driven end).
# Run (host first, client about 3 s later; both log wall-clock seconds so the logs can be compared):
#   <godot> --headless --path . -s res://dev/hide_net_test.gd -- nosteam host
#   <godot> --headless --path . -s res://dev/hide_net_test.gd -- nosteam client
# Expects Hide.tscn skill_name "Hide". Durations: level 1 = base_duration. The client script waits for
# the cooldown it gets from the host, so any cooldown value works.
# Client: buy Hide -> hide (lasts the duration) -> press again during the cooldown (refused) -> after the
# cooldown hide + aim (ends) -> after the cooldown hide + Disguise (ends Hide, tree stays) -> after the
# cooldown hide + die (ends).
# Host: prints every change of the client copy's (Hide.active, Archer visible, Decoy visible).
extends SceneTree

var role := ""
var f := 0
var t0 := 0
var w
var me
var hide
var phase := 0
var phase_t := 0
var last_state := ""

func _initialize():
	role = "host" if "host" in OS.get_cmdline_user_args() else "client"
	root.add_child(load("res://Scenes/World.tscn").instantiate())

func clock() -> String:
	return "%.2f" % fmod(Time.get_unix_time_from_system(), 1000.0)

func say(m: String):
	print("[hide:%s %s] %s" % [role, clock(), m])

func now() -> int:
	return Time.get_ticks_msec()

func next(p: int):
	phase = p
	phase_t = now()

func elapsed() -> int:
	return now() - phase_t

func ready_now() -> bool:
	return w.my_skill_ready("Hide")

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
	if w == null:
		return false
	if role == "host":
		for p in get_nodes_in_group("Players"):
			if p.name == "1":
				continue
			var h = p.skill_tree.get_node("Skill_container/Hide")
			var s := "hide.active=%s archer.visible=%s decoy.visible=%s" % [h.active, p.get_node("Archer_packed").visible, p.get_node("Decoy").visible]
			if s != last_state:
				last_state = s
				say("client copy: " + s)
		if t0 > 0 and now() - t0 > 85000:
			quit()
		return false
	me = w.get_node_or_null(str(root.multiplayer.get_unique_id()))
	if me == null or not me.is_physics_processing() or f < 200:
		return false
	hide = me.skill_tree.get_node("Skill_container/Hide")
	var lvl: int = me.skill_tree.hide_button.level
	match phase:
		0:
			w.request_buy.rpc_id(1, "Hide")
			w.request_buy.rpc_id(1, "Disguise")
			next(1)
		1:
			if elapsed() < 1000:
				return false
			say("bought Hide level %d, slots %s, own archer visible %s" % [lvl, w.my_slots, me.get_node("Archer_packed").visible])
			say("ACTION hide (expect hidden on the host for %.1f s)" % hide.get_duration(lvl))
			hide.try_use(lvl)
			next(2)
		2:
			if elapsed() < 1000:
				return false
			say("own copy while hidden: hide.active=%s own archer visible=%s (expect true, true)" % [hide.active, me.get_node("Archer_packed").visible])
			say("ACTION press again during the cooldown (expect refused, ready=%s)" % ready_now())
			hide.try_use(lvl)
			next(3)
		3:
			if not ready_now() or hide.active:
				return false
			say("ACTION hide, then aim 1 s later (expect Hide to end at the aim)")
			hide.try_use(lvl)
			next(4)
		4:
			if elapsed() < 1000:
				return false
			me.bow.aiming = true
			say("ACTION aiming = true")
			next(5)
		5:
			if elapsed() < 500:
				return false
			me.bow.aiming = false
			next(6)
		6:
			if not ready_now() or hide.active:
				return false
			say("ACTION hide, then Disguise 1 s later (expect Hide to end, decoy shown, archer stays hidden)")
			hide.try_use(lvl)
			next(7)
		7:
			if elapsed() < 1000:
				return false
			var d = me.skill_tree.get_node("Skill_container/Disguise")
			d.try_use(me.skill_tree.disguise_button.level)
			say("ACTION disguise")
			next(8)
		8:
			if elapsed() < 1500:
				return false
			me.skill_tree.get_node("Skill_container/Disguise").request_end()
			say("ACTION end disguise")
			next(9)
		9:
			if not ready_now() or hide.active:
				return false
			say("ACTION hide, then die 1 s later (expect Hide to end at the death)")
			hide.try_use(lvl)
			next(10)
		10:
			if elapsed() < 1000:
				return false
			me.is_dead = true
			say("ACTION is_dead = true")
			next(11)
		11:
			if elapsed() < 2000:
				return false
			say("done")
			quit()
	return false
