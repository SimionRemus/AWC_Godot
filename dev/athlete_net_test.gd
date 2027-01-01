# DEV ONLY, not shipped. Two-process test of Athlete (debug stage). Host first, client about 3 s later:
#   dev/agent_test.sh script res://dev/athlete_net_test.gd -- nosteam host
#   dev/agent_test.sh script res://dev/athlete_net_test.gd -- nosteam client
# Client: buys Athlete 1..3 one by one and measures its own horizontal speed while injected Forward (+Sprint/+Crouch) input is held:
# run at levels 0-3 (10, 11, 12.5, 15 m/s), walk and crouch at level 3 (7.5, 3.75), run again after refunding (10).
# Host: only keeps running; after the run grep its log for "[PLAUSIBILITY]" (there must be none).
extends SceneTree

var role := ""
var f := 0
var t0 := 0
var ready_t := 0
var w
var me
var i := 0
var step_t := 0
var stage := 0
var samples := []
var results := []
var fell := false

# name, action before (buy / refund / ""), keys, expected m/s
var steps := [
	["run L0", "", ["Forward", "Sprint"], 10.0],
	["run L1", "buy", ["Forward", "Sprint"], 11.0],
	["run L2", "buy", ["Forward", "Sprint"], 12.5],
	["run L3", "buy", ["Forward", "Sprint"], 15.0],
	["walk L3", "", ["Forward"], 7.5],
	["crouch L3", "", ["Forward", "Crouch"], 3.75],
	["run after refund", "refund", ["Forward", "Sprint"], 10.0],
]

func _initialize():
	role = "host" if "host" in OS.get_cmdline_user_args() else "client"
	root.add_child(load("res://Scenes/World.tscn").instantiate())

func say(m: String):
	print("[athlete:%s] %s" % [role, m])

func check(name: String, ok: bool, detail: String):
	var line := "[CHECK] %s: %s %s" % [name, detail, "ok" if ok else "BAD"]
	results.append(line)
	say(line)

func now() -> int:
	return Time.get_ticks_msec()

func finish():
	for k in ["Forward", "Sprint", "Crouch"]:
		Input.action_release(k)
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
		if now() - t0 > 60000 and t0 > 0:
			say("timeout quit")
			finish()
		return false
	if w:
		me = w.get_node_or_null(str(root.multiplayer.get_unique_id()))
	if me == null or not me.is_physics_processing() or f < 200 or not me.on_floor:
		return false
	if ready_t == 0:
		ready_t = now()
		step_t = now()
	if me.global_position.y < -20 and not fell:
		fell = true
		say("fell off the map, abort")
		finish()
		return false
	var e := now() - step_t
	var s = steps[i]
	match stage:
		0:
			# action before the step, then face the other way so we bounce between the walls
			if s[1] == "buy":
				w.request_buy.rpc_id(1, "Athlete")
			elif s[1] == "refund":
				for k in 3:
					w.request_refund.rpc_id(1, "Athlete")
			me.rotate_y(PI)
			stage = 1
			step_t = now()
		1:
			if e > 800:
				for k in s[2]:
					Input.action_press(k, 1.0)
				samples.clear()
				stage = 2
				step_t = now()
		2:
			if e > 600 and e < 1300:
				samples.append(Vector2(me.velocity.x, me.velocity.z).length())
			if e > 1400:
				for k in ["Forward", "Sprint", "Crouch"]:
					Input.action_release(k)
				var peak := 0.0
				var mean := 0.0
				for v in samples:
					peak = max(peak, v)
					mean += v
				mean /= max(samples.size(), 1)
				var want: float = s[3]
				check(s[0], abs(peak - want) < 0.3 and abs(mean - want) < 0.6, "want %.2f, peak %.2f, mean %.2f (level %d, %d samples) at %s" % [want, peak, mean, w.my_levels.get("Athlete", 0), samples.size(), me.global_position])
				i += 1
				stage = 0
				step_t = now()
				if i >= steps.size():
					finish()
	return false
