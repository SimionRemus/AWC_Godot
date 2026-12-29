
# DEV ONLY, not shipped. Single-process test of the skill slots (host buys for itself, RPCs called directly).
# Run: dev/agent_test.sh script res://dev/slot_test.gd nosteam
# Marks Athlete, Blink, Dodge, Blur as active at runtime (Disguise already is) to fill and overflow the 4 slots.
extends SceneTree

var f := 0
var step := 0
var wait_until := 0
var me
var w

func _initialize():
	root.add_child(load("res://Scenes/World.tscn").instantiate())

func say(msg: String):
	print("[slot] ", msg)

func check(what: String, want_slots: Array, want_gold: int):
	var host_slots: Array = w.get_slots("1")
	var ok: bool = w.my_slots == want_slots and host_slots == want_slots and w.my_gold == want_gold
	say("[CHECK] %s: my %s host %s gold %d want %s gold %d %s" % [what, w.my_slots, host_slots, w.my_gold, want_slots, want_gold, "ok" if ok else "BAD"])

# [action, skill, description, expected slots, expected gold]; gold starts at 100, every root level costs level+1
var plan := [
	["buy", "Disguise", "first active skill takes slot 0", ["Disguise", "", "", ""], 99],
	["buy", "Disguise", "level 2 takes no new slot", ["Disguise", "", "", ""], 97],
	["buy", "Athlete", "slot 1", ["Disguise", "Athlete", "", ""], 96],
	["buy", "Blink", "slot 2", ["Disguise", "Athlete", "Blink", ""], 95],
	["buy", "Dodge", "slot 3", ["Disguise", "Athlete", "Blink", "Dodge"], 94],
	["buy", "Blur", "fifth active refused, gold unchanged", ["Disguise", "Athlete", "Blink", "Dodge"], 94],
	["refund", "Athlete", "refund to 0 empties slot 1, no shift", ["Disguise", "", "Blink", "Dodge"], 95],
	["buy", "Blur", "new skill reuses the hole at slot 1", ["Disguise", "Blur", "Blink", "Dodge"], 94],
	["refund", "Disguise", "Disguise level 2 -> 1 keeps its slot", ["Disguise", "Blur", "Blink", "Dodge"], 96],
	["refund", "Disguise", "Disguise level 1 -> 0 empties slot 0", ["", "Blur", "Blink", "Dodge"], 97],
]

func _process(_d):
	f += 1
	if f == 5:
		root.get_node("NetworkManager").host_local()
	w = root.get_node_or_null("World")
	if w:
		me = w.get_node_or_null("1")
	if me == null or f < 120:
		return false
	if step == 0:
		for n in ["Athlete", "Blink", "Dodge", "Blur"]:
			me.skill_tree.find_child(n, true, false).is_active = true
		w.gold["1"] = 100
		w.push_gold("1")
		step = 1
		wait_until = f + 10
		return false
	if f < wait_until:
		return false
	var i: int = (step - 1) / 2
	if i >= plan.size():
		say("done")
		quit()
		return false
	if step % 2 == 1:
		if plan[i][0] == "buy":
			w.request_buy.rpc_id(1, plan[i][1])
		else:
			w.request_refund.rpc_id(1, plan[i][1])
		wait_until = f + 10
	else:
		check(plan[i][2], plan[i][3], plan[i][4])
		wait_until = f + 2
	step += 1
	return false
