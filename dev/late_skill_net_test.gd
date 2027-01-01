# DEV ONLY, not shipped. Late-joiner skill state test (debug stage). Host first, client about 4 s later:
#   dev/agent_test.sh script res://dev/late_skill_net_test.gd -- nosteam host [hide]
#   dev/agent_test.sh script res://dev/late_skill_net_test.gd -- nosteam client [hide]
# Host: buys Draw Strength 3, Dodge 1 and Disguise 2 (or Hide 1 with "hide"), activates Dodge and Disguise/Hide
# (durations raised on the host copy so they last), then waits.
# Client: joins afterwards and checks that the host's player looks active on ITS copy: draw_level, Dodge
# (active, collision layer 0), Disguise (active, decoy visible, archer hidden) or Hide (active, archer and name hidden).
extends SceneTree

var role := ""
var hide_mode := false
var f := 0
var t0 := 0
var w
var me
var stage := 0
var step_t := 0
var results := []

func _initialize():
	var a = OS.get_cmdline_user_args()
	role = "host" if "host" in a else "client"
	hide_mode = "hide" in a
	root.add_child(load("res://Scenes/World.tscn").instantiate())

func say(m: String):
	print("[late:%s] %s" % [role, m])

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
	me = w.get_node_or_null(str(root.multiplayer.get_unique_id()))
	if me == null or not me.is_physics_processing() or f < 200 or not me.on_floor:
		return false
	var e := now() - step_t
	var box = me.get_node("Skill_tree/Skill_container")
	if role == "host":
		match stage:
			0:
				for k in 3:
					w.request_buy.rpc_id(1, "DrawStrength")
				w.request_buy.rpc_id(1, "Dodge")
				if hide_mode:
					w.request_buy.rpc_id(1, "Hide")
				else:
					for k in 2:
						w.request_buy.rpc_id(1, "Disguise")
				stage = 1
				step_t = now()
			1:
				if e > 600:
					box.get_node("Dodge").base_duration = 60.0
					box.get_node("Hide").base_duration = 60.0
					box.get_node("Dodge").try_use(w.my_levels.get("Dodge", 0))
					if hide_mode:
						box.get_node("Hide").try_use(w.my_levels.get("Hide", 0))
					else:
						box.get_node("Disguise").try_use(w.my_levels.get("Disguise", 0))
					stage = 2
					step_t = now()
			2:
				if e > 500:
					say("host levels %s dodge %s disguise %s hide %s" % [str(w.my_levels), box.get_node("Dodge").active, box.get_node("Disguise").active, box.get_node("Hide").active])
					stage = 3
					step_t = now()
			3:
				if e > 30000:
					finish()
		return false
	# client
	match stage:
		0:
			stage = 1
			step_t = now()
		1:
			if e > 2500:
				var p = w.get_node_or_null("1")
				if p == null:
					check("host player exists on client", false, "")
					finish()
					return false
				var hb = p.get_node("Skill_tree/Skill_container")
				check("draw_level of host player", p.draw_level == 3, str(p.draw_level))
				check("Dodge active", hb.get_node("Dodge").active, "")
				check("Dodge layer 0", p.collision_layer == 0, str(p.collision_layer))
				if hide_mode:
					check("Hide active", hb.get_node("Hide").active, "")
					check("archer hidden", not p.get_node("Archer_packed").visible, "")
					check("name hidden", not p.get_node("Name").visible, "")
				else:
					check("Disguise active", hb.get_node("Disguise").active, "")
					check("decoy visible", p.get_node("Decoy").visible, "")
					check("archer hidden", not p.get_node("Archer_packed").visible, "")
				check("own draw_level untouched", me.draw_level == 0, str(me.draw_level))
				finish()
	return false
