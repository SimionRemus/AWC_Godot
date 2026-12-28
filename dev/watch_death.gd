# DEV ONLY, not shipped. Scripted two-process check of death/respawn sync (D3 step 6), made to be WATCHED in two windows.
# Start the host first, then the client about 3 s later (same terminal is fine, use & and sleep 3). Windowed example:
#   B=~/Applications/Godot-4.7.2/Godot_v4.7.2-stable_linux.x86_64
#   $B --path . --resolution 960x600 --position 0,80 -s res://dev/watch_death.gd -- nosteam host aimkill &
#   sleep 3; $B --path . --resolution 960x600 --position 980,80 -s res://dev/watch_death.gd -- nosteam client aimkill
# Add --headless to run without windows (the log lines still print).
# Scenarios (last argument):
#   late     the host kills itself 7 s after hosting; the client joins about 2 s later and should see a dead player,
#            which respawns when the host's own timer ends.
#   aimkill  both players are placed 4 m apart facing each other, both press Aim, the client shoots the aiming host.
#            Watch the death, the respawn and that nobody keeps a stuck aim pose afterwards.
#   dance    both players are placed 4 m apart facing each other and both press Dance at the same time; the check at the
#            end wants both back in Onground (the Dance animation is about 20 s long).
# Extra switches: --max-fps N on the Godot command line emulates a slow machine (several physics ticks per frame).
# The log prints one line whenever a player's (is_dead, animation state, aiming, aim IK running, nocked arrow visible) changes.
extends SceneTree

var role := ""
var scenario := ""
var f := 0
var t_start := 0.0
var t0 := -1.0
var joined := false
var done := {}
var last := {}
var seen := {}
var shooter_role := "client" # "hostkill" user arg: the host shoots the client instead

func _initialize():
	var args := OS.get_cmdline_user_args()
	role = "host" if args.has("host") else "client"
	scenario = "late" if args.has("late") else ("dance" if args.has("dance") else ("suicide" if args.has("suicide") else ("teleport" if args.has("teleport") else ("streak" if args.has("streak") else "aimkill"))))
	if args.has("hostkill"):
		scenario = "aimkill"
		shooter_role = "host"
	t_start = Time.get_ticks_msec() / 1000.0
	root.add_child(load("res://Scenes/World.tscn").instantiate())

func now() -> float:
	return Time.get_ticks_msec() / 1000.0 - t_start

func nm():
	return root.get_node("NetworkManager")

func own():
	var w = root.get_node_or_null("World")
	if w == null:
		return null
	var p = w.get_node_or_null(str(root.multiplayer.get_unique_id()))
	if p and p.is_multiplayer_authority():
		return p
	return null

func press(action: String, pressed := true):
	var e := InputEventAction.new()
	e.action = action
	e.pressed = pressed
	Input.parse_input_event(e)

func say(msg: String):
	print("[", role, " t=%.1f] " % now(), msg)

var arrows_seen := {}
func log_arrows():
	# first sight of each arrow (child of its shooter): start position and direction, to compare host vs client logs
	for p in get_nodes_in_group("Players"):
		for c in p.get_children():
			if c is RigidBody3D and not arrows_seen.has(c.get_instance_id()):
				arrows_seen[c.get_instance_id()] = true
				var n := 0
				for k in arrows_seen:
					n += 1
				var pos: Vector3 = c.global_position
				var dir: Vector3 = c.global_transform.basis.y
				say("[ARROW] shooter %s pos=(%.2f %.2f %.2f) dir=(%.2f %.2f %.2f)" % [p.name, pos.x, pos.y, pos.z, dir.x, dir.y, dir.z])

func log_states():
	log_arrows()
	for p in get_nodes_in_group("Players"):
		var node = p.get_node("AnimationTree").get("parameters/playback").get_current_node()
		seen[str(p.name) + "|" + str(node)] = true
		var key = [p.is_dead, node, p.bow.aiming, p.bow.aim_ik.is_running(), p.bow.nocked_arrow.visible, p.dancing]
		if last.get(p.name) != key:
			last[p.name] = key
			say("player %s dead=%s anim=%s aiming=%s ik=%s nocked=%s dancing=%s%s" % [p.name, key[0], key[1], key[2], key[3], key[4], key[5], " (mine)" if p.is_multiplayer_authority() else ""])

func ready_to_start() -> bool:
	var me = own()
	if me == null or not me.is_physics_processing():
		return false
	var ps = get_nodes_in_group("Players")
	if ps.size() < 2:
		return false
	for p in ps:
		if not p.on_floor:
			return false
	return true

func place(me, z: float, yaw: float):
	me.position = Vector3(0, 0.3, z)
	me.rotation = Vector3(0, yaw, 0)
	me.get_node("Head").rotation.x = 0.0
	me.velocity = Vector3.ZERO

func _process(_d):
	f += 1
	if role == "host" and f == 5:
		nm().host_local()
	if role == "client" and not joined:
		if (scenario == "late" and now() >= 5.5) or (scenario != "late" and f >= 60):
			joined = true
			nm().join_local("127.0.0.1")
			say("joining")
	log_states()
	var me = own()
	if scenario == "late":
		run_late(me)
	elif scenario == "dance":
		run_dance(me)
	elif scenario == "suicide":
		run_suicide(me)
	elif scenario == "teleport":
		run_teleport(me)
	elif scenario == "streak":
		run_streak(me)
	else:
		run_aimkill(me)
	return false

func run_late(me):
	var w = root.get_node_or_null("World")
	if role == "host" and w and now() >= 2.0 and not done.has("seed"):
		done["seed"] = true
		w.scores = {"1": 4, "77": 2}
		w.set_scores.rpc(w.scores)
		say("host seeded scores")
	if role == "client" and w and now() >= 12.0 and not done.has("scorecheck"):
		done["scorecheck"] = true
		var ok: bool = w.scores.get("1", 0) == 4 and w.scores.get("77", 0) == 2
		say("[CHECK] late joiner scores %s (scores=%s)" % ["ok" if ok else "BAD", w.scores])
	if role == "host":
		if me and now() >= 7.0 and not done.has("die"):
			done["die"] = true
			say("host dies now")
			me.is_dead = true
		if now() >= 45.0:
			quit()
	elif now() >= 40.0:
		quit()

func run_suicide(me):
	# client presses Die, then again while dead (must not count twice); later the host presses Die once.
	# Expected scores on both peers: client -1, host -1.
	if t0 < 0.0:
		if ready_to_start():
			t0 = now()
			say("both players on the floor, starting")
		return
	var t := now() - t0
	var w = root.get_node("World")
	if role == "client":
		if t >= 1.0 and not done.has("die1"):
			done["die1"] = true
			press("Die", true)
		if t >= 1.2 and not done.has("die1_up"):
			done["die1_up"] = true
			press("Die", false)
		if t >= 2.0 and not done.has("die2"):
			done["die2"] = true
			press("Die", true)
		if t >= 2.2 and not done.has("die2_up"):
			done["die2_up"] = true
			press("Die", false)
		if t >= 4.0 and done.has("die2_up") and not me.is_dead and not done.has("die4"):
			done["die4"] = true
			say("client respawned, suicides again")
			press("Die", true)
		if done.has("die4") and not done.has("die4_up"):
			done["die4_up"] = true
			press("Die", false)
	else:
		if t >= 3.0 and not done.has("die3"):
			done["die3"] = true
			press("Die", true)
		if t >= 3.2 and not done.has("die3_up"):
			done["die3_up"] = true
			press("Die", false)
	if t >= 24.0 and not done.has("check"):
		done["check"] = true
		var cid: int = root.multiplayer.get_unique_id() if role == "client" else 0
		var total := 0
		var ok := true
		for k in w.scores:
			total += int(w.scores[k])
		for p in get_nodes_in_group("Players"):
			var want: int = -1 if str(p.name) == "1" else -2
			if w.scores.get(str(p.name), 0) != want:
				ok = false
		say("[CHECK] suicide scores %s (host -1, client -2; scores=%s, players=%d)" % ["ok" if ok and total == -3 else "BAD", w.scores, get_nodes_in_group("Players").size()])
		say("[CHECK] suicide my_gold = %d want 0 %s (never below 0)" % [w.my_gold, "ok" if w.my_gold == 0 else "BAD"])
	if t >= 26.0:
		quit()

func run_teleport(me):
	# client moves itself 50 m at t=2 s; the host's log must contain a [PLAUSIBILITY] line for it.
	if t0 < 0.0:
		if ready_to_start():
			t0 = now()
			say("both players on the floor, starting")
		return
	var t := now() - t0
	if role == "client" and t >= 2.0 and not done.has("tp"):
		done["tp"] = true
		say("client teleports itself 50 m, from %s" % me.position)
		me.position += Vector3(50, 0, 0)
	if role == "client" and t >= 8.0 and not done.has("pos"):
		done["pos"] = true
		say("[CHECK] client position now %s" % me.position)
	if t >= 10.0:
		quit()

func run_streak(me):
	# Host-logic test, no real arrows: the host calls World.arrow_hit 5 times with the client as shooter and itself as victim.
	# Rewards 1,1,1,2 (4th in a row) -> client gold 1+5 = 6. Then the client suicides (gold 5, streak reset)
	# and the host calls arrow_hit once more: reward 1 again -> 6. Host gold stays 1 (start).
	if t0 < 0.0:
		if ready_to_start():
			t0 = now()
			say("both players on the floor, starting")
		return
	var t := now() - t0
	var w = root.get_node("World")
	if role == "host" and t >= 1.0 and not done.has("kills"):
		done["kills"] = true
		var client_name := ""
		for p in get_nodes_in_group("Players"):
			if str(p.name) != "1":
				client_name = str(p.name)
		for i in 4:
			w.arrow_hit.rpc("1", client_name)
		say("host called arrow_hit 4 times for client %s" % client_name)
	if role == "client" and t >= 3.0 and not done.has("chk1"):
		done["chk1"] = true
		say("[CHECK] streak after 4 kills my_gold = %d want 6 %s" % [w.my_gold, "ok" if w.my_gold == 6 else "BAD"])
	if role == "client" and t >= 3.5 and not done.has("die"):
		done["die"] = true
		press("Die", true)
	if role == "client" and t >= 3.7 and not done.has("die_up"):
		done["die_up"] = true
		press("Die", false)
	if role == "host" and t >= 5.0 and not done.has("kill5"):
		done["kill5"] = true
		var client_name := ""
		for p in get_nodes_in_group("Players"):
			if str(p.name) != "1":
				client_name = str(p.name)
		w.arrow_hit.rpc("1", client_name)
		say("host called arrow_hit once more")
	if t >= 7.0 and not done.has("chk2"):
		done["chk2"] = true
		var want: int = 1 if role == "host" else 6
		say("[CHECK] streak final my_gold = %d want %d %s" % [w.my_gold, want, "ok" if w.my_gold == want else "BAD"])
	if t >= 9.0:
		quit()

func run_dance(me):
	if t0 < 0.0:
		if ready_to_start():
			t0 = now()
			say("both players on the floor, starting")
		return
	var t := now() - t0
	if t >= 1.0 and not done.has("place"):
		done["place"] = true
		place(me, 2.0 if role == "host" else -2.0, 0.0 if role == "host" else PI)
		say("placed, facing each other")
	if t >= 3.0 and not done.has("dance"):
		done["dance"] = true
		press("Dance", true)
		say("Dance pressed")
	if t >= 3.2 and not done.has("dance_up"):
		done["dance_up"] = true
		press("Dance", false)
	if t >= 28.0 and not done.has("check"):
		done["check"] = true
		for p in get_nodes_in_group("Players"):
			var node = p.get_node("AnimationTree").get("parameters/playback").get_current_node()
			var ok: bool = node == "Onground" and not p.dancing and seen.has(str(p.name) + "|Dance")
			say("[CHECK] player %s %s (anim=%s dancing=%s, entered Dance: %s)" % [p.name, "ok" if ok else "BAD", node, p.dancing, seen.has(str(p.name) + "|Dance")])
	if t >= (30.0 if role == "host" else 29.0):
		quit()

func run_aimkill(me):
	if t0 < 0.0:
		if ready_to_start():
			t0 = now()
			say("both players on the floor, starting")
		return
	var t := now() - t0
	if t >= 1.0 and not done.has("place"):
		done["place"] = true
		if role == "host":
			place(me, 2.0, 0.0)
		else:
			place(me, -2.0, PI)
		say("placed, facing each other")
	if t >= 3.0 and not done.has("aim"):
		done["aim"] = true
		press("Aim", true)
		say("Aim pressed")
	if role == shooter_role and t >= 5.0 and not done.has("shoot"):
		done["shoot"] = true
		press("Shoot", true)
		say("Shoot pressed")
	if role == shooter_role and t >= 5.2 and not done.has("shoot_up"):
		done["shoot_up"] = true
		press("Shoot", false)
	# second shot at the (still lying) dead victim: the score must not count it
	if role == shooter_role and t >= 8.0 and not done.has("reaim_up"):
		done["reaim_up"] = true
		press("Aim", false)
	if role == shooter_role and t >= 8.2 and not done.has("reaim"):
		done["reaim"] = true
		press("Aim", true)
	if role == shooter_role and t >= 9.7 and not done.has("shoot2"):
		done["shoot2"] = true
		press("Shoot", true)
		say("Second Shoot pressed (victim should be dead)")
	if role == shooter_role and t >= 9.9 and not done.has("shoot2_up"):
		done["shoot2_up"] = true
		press("Shoot", false)
	if t >= 2.5 and t < 3.0 and f % 10 == 0:
		for p in get_nodes_in_group("Players"):
			say("POS player %s y=%.3f z=%.3f floor=%s vel_y=%.2f%s" % [p.name, p.global_position.y, p.global_position.z, p.on_floor, p.velocity.y, " (mine)" if p.is_multiplayer_authority() else ""])
	if t >= 18.0 and not done.has("check"):
		done["check"] = true
		for p in get_nodes_in_group("Players"):
			var node = p.get_node("AnimationTree").get("parameters/playback").get_current_node()
			var entered_aim: bool = seen.has(str(p.name) + "|Aim")
			var entered_death: bool = seen.has(str(p.name) + "|Death")
			var is_victim: bool = (str(p.name) == "1") == (shooter_role == "client")
			var want_score: int = 0 if is_victim else 1
			var ok: bool = not p.is_dead and node == "Onground" and not p.bow.aim_ik.is_running() and not p.bow.nocked_arrow.visible and entered_aim and entered_death == is_victim
			say("[CHECK] player %s %s (dead=%s anim=%s ik=%s nocked=%s, entered Aim: %s, entered Death: %s, victim: %s)" % [p.name, "ok" if ok else "BAD", p.is_dead, node, p.bow.aim_ik.is_running(), p.bow.nocked_arrow.visible, entered_aim, entered_death, is_victim])
			var host_score: int = int(root.get_node("World").scores.get(str(p.name), 0))
			if p.is_multiplayer_authority():
				var g: int = root.get_node("World").my_gold
				var want_gold: int = 1 if is_victim else 2
				say("[CHECK] my_gold (%s) = %d want %d %s" % [p.name, g, want_gold, "ok" if g == want_gold else "BAD"])
			say("[CHECK] World.scores[%s] = %d want %d %s (scores=%s)" % [p.name, host_score, want_score, "ok" if host_score == want_score else "BAD", root.get_node("World").scores])
	if t >= 19.0 and not done.has("release"):
		done["release"] = true
		press("Aim", false)
	if t >= (26.0 if role == "host" else 25.0):
		quit()
