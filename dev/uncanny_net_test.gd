# DEV ONLY, not shipped. Two-process test of Uncanny Reflexes (debug stage). Host first, client about 3 s later:
#   dev/agent_test.sh script res://dev/uncanny_net_test.gd -- nosteam host
#   dev/agent_test.sh script res://dev/uncanny_net_test.gd -- nosteam client
# Host: buys Uncanny Reflexes x3 for itself, forces the chance to 1 on its copies (it rolls), checks that an arrow shot
# straight down on it does not kill it, then refunds and checks that the next arrow kills it.
# Client: shoots the host twice from 4 m above (same shot as arrow_swap_net_test) and reports the arrow's ignore/pass state.
extends SceneTree

var role := ""
var f := 0
var t0 := 0
var seen_t := 0
var ready_t := 0
var w
var me
var step := 0
var results := []

func _initialize():
	role = "host" if "host" in OS.get_cmdline_user_args() else "client"
	root.add_child(load("res://Scenes/World.tscn").instantiate())

func say(m: String):
	print("[uncanny:%s] %s" % [role, m])

func check(name: String, ok: bool, detail: String):
	var line := "[CHECK] %s: %s %s" % [name, detail, "ok" if ok else "BAD"]
	results.append(line)
	say(line)

func now() -> int:
	return Time.get_ticks_msec()

func finish():
	say("---- summary ----")
	for r in results:
		say(r)
	quit()

func basis_along(dir: Vector3) -> Basis:
	var y := dir.normalized()
	var ref := Vector3.RIGHT if abs(y.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var z := ref.cross(y).normalized()
	var x := y.cross(z)
	return Basis(x, y, z)

func fire_down(target: Node3D):
	me.bow.shot_counter += 1
	var from: Vector3 = target.global_position + Vector3.UP * 4.0
	me.bow.rpc("fire", Transform3D(basis_along(Vector3(0.03, -1, 0)), from), me.bow.shot_counter)

func arrow_state(a) -> String:
	if not is_instance_valid(a):
		return "no arrow"
	return "ignored %s passed %s" % [a.ignored, a.passed]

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
		var cp = null
		for p in get_nodes_in_group("Players"):
			if p.name != "1":
				cp = p
		if cp == null:
			return false
		if seen_t == 0:
			seen_t = now()
		var e := now() - seen_t
		var hp = w.get_node("1")
		for p in get_nodes_in_group("Players"):
			p.skill_tree.get_node("Skill_container/UncannyReflexes").chance_by_level.assign([0.0, 1.0, 1.0, 1.0])
		if step == 0 and e > 500:
			for i in 3:
				w.request_buy.rpc_id(1, "UncannyReflexes")
			step = 1
		elif step == 1 and e > 2000:
			check("host owns Uncanny Reflexes 3", w.skill_level("1", "UncannyReflexes") == 3, "level %d" % w.skill_level("1", "UncannyReflexes"))
			step = 2
		elif step == 2 and e > 12000:
			check("chance 1: arrow passed through, host alive", not hp.is_dead, "is_dead %s" % hp.is_dead)
			check("host copy of the arrow ignored and passed", cp.bow.last_arrow != null and cp.bow.last_arrow.ignored.has("1") and cp.bow.last_arrow.passed.has("1"), arrow_state(cp.bow.last_arrow))
			var mesh = hp.get_node("Archer_packed/Armature/GeneralSkeleton/Akai")
			check("flash ended (overlay restored)", mesh.material_overlay == null, "")
			for i in 3:
				w.request_refund.rpc_id(1, "UncannyReflexes")
			step = 3
		elif step == 3 and e > 13500:
			check("refunded", w.skill_level("1", "UncannyReflexes") == 0, "level %d" % w.skill_level("1", "UncannyReflexes"))
			step = 4
		elif step == 4 and e > 22000:
			check("no skill: arrow kills the host", hp.is_dead, "is_dead %s" % hp.is_dead)
			check("no skill: arrow not ignored", cp.bow.last_arrow != null and not cp.bow.last_arrow.ignored.has("1"), arrow_state(cp.bow.last_arrow))
			finish()
		if now() - t0 > 60000:
			say("timeout quit")
			finish()
		return false
	if w:
		me = w.get_node_or_null(str(root.multiplayer.get_unique_id()))
	if me == null or not me.is_physics_processing() or f < 200:
		return false
	if ready_t == 0:
		ready_t = now()
	var e := now() - ready_t
	var hp = w.get_node_or_null("1")
	if hp == null:
		return false
	if step == 0 and e > 6000:
		fire_down(hp)
		step = 1
	elif step == 1 and e > 13000:
		check("client copy of the arrow ignored and passed", arrow_state(me.bow.last_arrow).contains("ignored [\"1\"]") and arrow_state(me.bow.last_arrow).contains("passed [\"1\"]"), arrow_state(me.bow.last_arrow))
		step = 2
	elif step == 2 and e > 16000:
		fire_down(hp)
		step = 3
	elif step == 3 and e > 24000:
		check("client: second arrow not ignored", not arrow_state(me.bow.last_arrow).contains("ignored [\"1\"]"), arrow_state(me.bow.last_arrow))
		finish()
	return false
