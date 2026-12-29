# DEV ONLY, not shipped. Calls Blink.find_destination() on the debug stage (World.use_full_stage = false)
# from fixed positions and view angles, and prints where the player would land.
# Run: dev/agent_test.sh script res://dev/blink_test.gd nosteam
# Debug stage facts (World.tscn): floor top y=0.08; platform top y=2.6, z -31.4..-11.4; wall2 (layer 253,
# NOT ground) z -23.9..-22.2, x -0.7..13.3, stands on the platform; wall (layer 255, counts as ground) z -32.7..-31.0.
extends SceneTree

var f := 0
var me
var blink

func _initialize():
	root.add_child(load("res://Scenes/World.tscn").instantiate())

# yaw 0 = looking along -Z; pitch in degrees, negative = looking down
func case(name: String, feet: Vector3, pitch: float, level: int, expect: String):
	me.global_position = feet
	me.rotation = Vector3.ZERO
	me.get_node("Head").rotation = Vector3(deg_to_rad(pitch), 0, 0)
	var dest: Vector3 = blink.find_destination(level)
	var txt: String = "refused" if dest == Vector3.INF else str(dest.snapped(Vector3(0.01, 0.01, 0.01)))
	print("[blink] %s: from %s pitch %.1f lvl %d -> %s (expect %s)" % [name, feet, pitch, level, txt, expect])

func _process(_d):
	f += 1
	if f == 5:
		root.get_node("NetworkManager").host_local()
	var w = root.get_node_or_null("World")
	if w:
		me = w.get_node_or_null("1")
	if me == null or f < 200:
		return false
	me.set_physics_process(false)
	blink = me.skill_tree.get_node("Skill_container/Blink")
	var eye_y: float = me.get_node("Head/Camera3D").global_position.y
	me.global_position = Vector3(0, 0.08, 10)
	var eye: float = me.get_node("Head/Camera3D").global_position.y - me.global_position.y
	print("[blink] eye height above feet: ", eye, " standing capsule disabled (=crouched): ", me.movement.collShape.disabled, " head y ", me.get_node("Head").position.y)
	# look at the platform 10 m ahead (z=-26, behind wall2) and 7 m ahead (z=-23, under wall2) from z=-16
	var p_through: float = -rad_to_deg(atan2(eye, 10.0))
	var p_under: float = -rad_to_deg(atan2(eye, 7.0))
	case("horizon on the floor", Vector3(0, 0.08, 10), 0, 1, "8 m ahead (z~2), feet ~eye height, then falls")
	case("45 deg down on the floor", Vector3(0, 0.08, 10), -45, 1, "~1.8 m ahead on the floor (z~8.2, y~0.13)")
	case("straight down", Vector3(0, 0.08, 10), -85, 1, "refused")
	case("through wall2 onto the platform behind it", Vector3(6, 2.6, -16), p_through, 3, "z~-26, y~2.65, behind wall2")
	case("line meets the platform under wall2", Vector3(6, 2.6, -16), p_under, 3, "stops on our side, z > -21.8")
	case("horizon at wall2, level 1 (8 m ends inside it?)", Vector3(6, 2.6, -15), 0, 1, "z -23 is inside wall2 -> step back to z~-21.8")
	case("horizon at wall (layer 255 = ground)", Vector3(20, 2.6, -25), 0, 3, "stops in front of wall at z~-30.6 (wall counts as ground)")
	print("[blink] done")
	quit()
	return false
