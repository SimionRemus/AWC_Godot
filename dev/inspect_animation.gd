# DEV ONLY, not shipped. Headless: hosts, then prints AnimationTree/AnimationPlayer state and bone poses.
#   ~/Applications/Godot-4.7.2/Godot_v4.7.2-stable_linux.x86_64 --headless --path . -s res://dev/inspect_animation.gd
extends SceneTree
var f := 0
func _initialize():
	root.add_child(load("res://Scenes/World.tscn").instantiate())
func _process(d):
	f += 1
	if f == 5:
		root.get_node("NetworkManager").host_local()
	if f == 150:
		var p = root.get_node("World/1")
		var at: AnimationTree = p.get_node("AnimationTree")
		var ap: AnimationPlayer = p.get_node("Archer_packed/AnimationPlayer")
		var sk: Skeleton3D = p.get_node("Archer_packed/Armature/GeneralSkeleton")
		print("AT active=", at.active, " anim_player=", at.anim_player, " callback=", at.callback_mode_process, " root_motion=", at.root_motion_track)
		print("AP root_node=", ap.root_node, " current=", ap.current_animation, " playing=", ap.is_playing(), " anims=", ap.get_animation_list().size())
		var pb = at.get("parameters/playback")
		print("playback=", pb, " cur=", pb.get_current_node() if pb else null)
		for b in ["LeftUpperArm","RightUpperArm","Hips","LeftUpperLeg"]:
			var i = sk.find_bone(b)
			print(b, " idx=", i, " pose_rot=", sk.get_bone_pose_rotation(i) if i>=0 else "-", " rest_rot=", sk.get_bone_rest(i).basis.get_rotation_quaternion() if i>=0 else "-")
		print("modifier count: ", sk.get_children().map(func(c): return c.name + ":" + c.get_class()))
		var ba = sk.get_node("BA3D_BowHand")
		print("BowHand bone=", ba.bone_name, " idx=", ba.bone_idx, " ext=", ba.use_external_skeleton)
		var ba2 = sk.get_node("BA3D_ArrowHand")
		print("ArrowHand bone=", ba2.bone_name, " idx=", ba2.bone_idx)
		print("bone names sample: ", [sk.get_bone_name(0), sk.get_bone_name(1), sk.get_bone_name(sk.get_bone_count()-1)], " count=", sk.get_bone_count())
		print("AP animations: ", Array(ap.get_animation_list()).slice(0,12))
		quit()
	return false
