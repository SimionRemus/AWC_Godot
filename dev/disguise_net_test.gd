# DEV ONLY, not shipped. Two-process test of Disguise after the try_use refactor, and its interaction with Hide.
# Run (host first, client about 3 s later; both log wall-clock seconds so the logs can be compared):
#   <godot> --headless --path . -s res://dev/disguise_net_test.gd -- nosteam host
#   <godot> --headless --path . -s res://dev/disguise_net_test.gd -- nosteam client
# Client buys Disguise (level 2 = 50% speed) and Hide, then: disguise -> key again (ends) -> key during the
# cooldown (refused) -> disguise + aim (ends) -> disguise + Hide (Disguise ends, player stays hidden) ->
# disguise + die (ends). Host prints every change of the client copy's skill and visibility state.
extends SceneTree

var role := ""
var f := 0
var t0 := 0
var w
var me
var dis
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
	print("[dis:%s %s] %s" % [role, clock(), m])

func now() -> int:
	return Time.get_ticks_msec()

func next(p: int):
	phase = p
	phase_t = now()

func elapsed() -> int:
	return now() - phase_t

func lvl() -> int:
	return me.skill_tree.disguise_button.level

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
			var d = p.skill_tree.get_node("Skill_container/Disguise")
			var h = p.skill_tree.get_node("Skill_container/Hide")
			var s := "disguise=%s hide=%s archer.visible=%s decoy.visible=%s" % [d.active, h.active, p.get_node("Archer_packed").visible, p.get_node("Decoy").visible]
			if s != last_state:
				last_state = s
				say("client copy: " + s)
		if t0 > 0 and now() - t0 > 70000:
			quit()
		return false
	me = w.get_node_or_null(str(root.multiplayer.get_unique_id()))
	if me == null or not me.is_physics_processing() or f < 200:
		return false
	dis = me.skill_tree.get_node("Skill_container/Disguise")
	hide = me.skill_tree.get_node("Skill_container/Hide")
	match phase:
		0:
			w.request_buy.rpc_id(1, "Disguise")
			w.request_buy.rpc_id(1, "Disguise")
			w.request_buy.rpc_id(1, "Hide")
			next(1)
		1:
			if elapsed() < 1000:
				return false
			say("bought Disguise level %d, slots %s" % [lvl(), w.my_slots])
			say("ACTION disguise")
			dis.try_use(lvl())
			next(2)
		2:
			if elapsed() < 1000:
				return false
			say("own: active=%s walkSpeed %.2f (expect 2.50) own archer visible %s" % [dis.active, me.movement.walkSpeed, me.get_node("Archer_packed").visible])
			say("ACTION key again (expect end)")
			dis.try_use(lvl())
			next(3)
		3:
			if elapsed() < 800:
				return false
			say("own: active=%s walkSpeed %.2f (expect 5.00)" % [dis.active, me.movement.walkSpeed])
			say("ACTION key during the cooldown (expect refused, ready=%s)" % w.my_skill_ready("Disguise"))
			dis.try_use(lvl())
			next(4)
		4:
			if not w.my_skill_ready("Disguise") or dis.active or elapsed() < 500:
				return false
			say("ACTION disguise, then aim 1 s later (expect end at the aim)")
			dis.try_use(lvl())
			next(5)
		5:
			if elapsed() < 1000:
				return false
			me.bow.aiming = true
			say("ACTION aiming = true")
			next(6)
		6:
			if elapsed() < 500:
				return false
			me.bow.aiming = false
			next(7)
		7:
			if not w.my_skill_ready("Disguise") or dis.active:
				return false
			say("ACTION disguise, then Hide 1 s later (expect Disguise to end, player hidden: archer and decoy both invisible)")
			dis.try_use(lvl())
			next(8)
		8:
			if elapsed() < 1000:
				return false
			hide.try_use(me.skill_tree.hide_button.level)
			say("ACTION hide")
			next(9)
		9:
			if not w.my_skill_ready("Disguise") or dis.active or hide.active or elapsed() < 500:
				return false
			say("ACTION disguise, then die 1 s later (expect end at the death)")
			dis.try_use(lvl())
			next(10)
		10:
			if elapsed() < 1000:
				return false
			me.is_dead = true
			say("ACTION is_dead = true")
			next(11)
		11:
			if elapsed() < 1500:
				return false
			say("own after death: active=%s walkSpeed %.2f (expect false, 5.00)" % [dis.active, me.movement.walkSpeed])
			say("done")
			quit()
	return false
