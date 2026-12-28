# DEV ONLY, not shipped. Single-process test of skill buying (host buys for itself) with real injected mouse clicks.
# Run: dev/agent_test.sh script res://dev/buy_test.gd nosteam
# Checks prices (root 1/2/3, child 2/3/4), max level, the child-needs-3/3-parent rule, "not enough gold",
# and that ONE click adds at most ONE level (owner saw doubled clicks).
extends SceneTree

var f := 0
var step := 0
var wait_until := 0
var me
var w
var log_lines: Array = []

func _initialize():
	root.add_child(load("res://Scenes/World.tscn").instantiate())

func say(msg: String):
	print("[buy] ", msg)

func button(n: String):
	return me.skill_tree.find_child(n, true, false)

func click(n: String, btn: int = MOUSE_BUTTON_LEFT):
	var b = button(n)
	var pos: Vector2 = b.get_global_rect().get_center()
	var mv := InputEventMouseMotion.new()
	mv.position = pos
	mv.global_position = pos
	Input.parse_input_event(mv)
	var e := InputEventMouseButton.new()
	e.button_index = btn
	e.position = pos
	e.global_position = pos
	e.pressed = true
	Input.parse_input_event(e)
	var u := InputEventMouseButton.new()
	u.button_index = btn
	u.position = pos
	u.global_position = pos
	u.pressed = false
	Input.parse_input_event(u)

func expect(what: String, n: String, want_level: int, want_gold: int):
	var b = button(n)
	var ok: bool = b.level == want_level and w.my_gold == want_gold
	say("[CHECK] %s: %s level %d want %d, gold %d want %d %s" % [what, n, b.level, want_level, w.my_gold, want_gold, "ok" if ok else "BAD"])

# each entry: [skill to click, description, expected level after, expected gold after]
var plan := [
	["Athlete", "root level 1 costs 1", 1, 19],
	["Athlete", "root level 2 costs 2", 2, 17],
	["Athlete", "root level 3 costs 3", 3, 14],
	["Athlete", "no level 4", 3, 14],
	["ArrowSwap", "child refused, parent Blink 0/3", 0, 14],
	["Blink", "Blink 1", 1, 13],
	["Blink", "Blink 2", 2, 11],
	["ArrowSwap", "child refused, parent Blink 2/3", 0, 11],
	["Blink", "Blink 3", 3, 8],
	["ArrowSwap", "child level 1 costs 2", 1, 6],
	["ArrowSwap", "child level 2 costs 3", 2, 3],
	["ArrowSwap", "child level 3 costs 4, only 3 gold", 2, 3],
	["Dodge", "Dodge 1", 1, 2],
	["Dodge", "Dodge 2", 2, 0],
	["Dodge", "Dodge 3, no gold", 2, 0],
	# right clicks (refunds): state now Athlete 3, Blink 3, ArrowSwap 2, Dodge 2, gold 0
	["Blink", "R: parent blocked while ArrowSwap has points", 3, 0, "R"],
	["ArrowSwap", "R: child level 2 refunds 3", 1, 3, "R"],
	["ArrowSwap", "R: child level 1 refunds 2", 0, 5, "R"],
	["ArrowSwap", "R: nothing to refund at 0", 0, 5, "R"],
	["Blink", "R: Blink 3 refunds 3, ArrowSwap locks again", 2, 8, "R"],
	["Athlete", "R: Athlete 3 refunds 3", 2, 11, "R"],
	["Dodge", "R: Dodge 2 refunds 2", 1, 13, "R"],
	["Dodge", "R: Dodge 1 refunds 1", 0, 14, "R"],
	["Dodge", "R: Dodge at 0", 0, 14, "R"],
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
		me.skill_tree.visible = true
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		me.pause_mouse_movement = true
		w.gold["1"] = 20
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
		click(plan[i][0], MOUSE_BUTTON_RIGHT if plan[i].size() > 4 else MOUSE_BUTTON_LEFT)
		wait_until = f + 15
	else:
		expect(plan[i][1], plan[i][0], plan[i][2], plan[i][3])
		if plan[i][1].begins_with("R: Blink 3"):
			var locked: bool = button("ArrowSwap").disabled
			say("[CHECK] ArrowSwap button disabled after Blink < 3: %s %s" % [locked, "ok" if locked else "BAD"])
		wait_until = f + 2
	step += 1
	return false
