# DEV ONLY, not shipped. Standalone check of the proposed Blink destination logic (owner's sketch):
# the line from the eye passes through obstacles and stops on the ground layer, up to the range.
# Run: dev/agent_test.sh script res://dev/blink_line_test.gd
extends SceneTree

const GROUND_MASK := 2
const STEP_BACK := 0.25
const MIN_DIST := 0.5
const LIFT := 0.05
var f := 0
var space
var capsule := CapsuleShape3D.new()

func add_trimesh(pos: Vector3, size: Vector3, layer: int):
	var body := StaticBody3D.new()
	body.collision_layer = layer
	var cs := CollisionShape3D.new()
	var m := BoxMesh.new()
	m.size = size
	cs.shape = m.create_trimesh_shape()
	body.add_child(cs)
	body.position = pos
	root.add_child(body)

func _initialize():
	capsule.height = 1.8
	capsule.radius = 0.4
	add_trimesh(Vector3(0, -0.5, 0), Vector3(200, 1, 200), 1 | 2)	# ground, top at y=0, layers 1+2
	add_trimesh(Vector3(4, 1, 0), Vector3(2, 2, 2), 1)	# rock x 3..5, y 0..2 (obstacle on the line)
	add_trimesh(Vector3(4, 1, 20), Vector3(4, 2, 4), 1)	# big rock x 2..6 at z=20, ground hit lands inside it

func is_free(feet: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = capsule
	q.transform = Transform3D(Basis(), feet + Vector3(0, 0.9, 0))
	q.collision_mask = 1
	return space.intersect_shape(q, 1).is_empty()

func count_hits(from: Vector3, to: Vector3) -> int:
	var dir: Vector3 = (to - from).normalized()
	var n := 0
	var a: Vector3 = from
	while n < 8:
		var hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(a, to, 1))
		if hit.is_empty():
			break
		n += 1
		a = hit.position + dir * 0.01
	return n

func is_inside(eye: Vector3, p: Vector3) -> bool:
	return count_hits(eye, p) != count_hits(p, eye)

func find_destination(start: Vector3, eye: Vector3, dir: Vector3, reach: float) -> Vector3:
	var hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + dir * reach, GROUND_MASK))
	var d: float = reach
	if hit:
		d = eye.distance_to(hit.position)
	while d >= MIN_DIST:
		var feet: Vector3 = eye + dir * d + Vector3.UP * LIFT
		if (feet - start).dot(dir) >= MIN_DIST and is_free(feet) and not is_inside(eye, feet + Vector3.UP * 0.9):
			return feet
		d -= STEP_BACK
	return Vector3.INF

func case(name: String, start: Vector3, target: Vector3, reach: float):
	var eye := start + Vector3(0, 1.8, 0)
	var dest := find_destination(start, eye, (target - eye).normalized(), reach)
	print("[blink] ", name, " -> ", "refused" if dest == Vector3.INF else str(dest.snapped(Vector3(0.01, 0.01, 0.01))))

func _process(_d):
	f += 1
	if f < 5:
		return false
	space = root.world_3d.direct_space_state
	case("sketch: through the rock, land on ground behind it (expect x~7, y 0.05)", Vector3(0, 0, 0), Vector3(7, 0, 0), 12)
	case("ground point beyond range (expect in the air at 8 m along the line)", Vector3(0, 0, 0), Vector3(20, 0, 0), 8)
	case("ground hit inside the big rock (expect stop before x=2, on our side)", Vector3(0, 0, 20), Vector3(4, 0, 20), 12)
	case("straight down (expect refused)", Vector3(0, 0, -20), Vector3(0.1, 0, -20), 12)
	case("horizon (expect 8 m away at eye height, then falls)", Vector3(0, 0, -40), Vector3(10, 1.8, -40), 8)
	quit()
	return false
