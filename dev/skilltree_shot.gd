# DEV ONLY, not shipped. Windowed screenshot of the opened skill tree (host, Blink 3/3 + ArrowSwap 1/3 bought).
# Run: <godot> --path . --resolution 1920x1080 -s res://dev/skilltree_shot.gd -- nosteam   -> /tmp/skilltree.png
extends SceneTree

var f := 0

func _initialize():
	root.add_child(load("res://Scenes/World.tscn").instantiate())

func _process(_d):
	f += 1
	if f == 5:
		root.get_node("NetworkManager").host_local()
	if f == 120:
		var w = root.get_node("World")
		var me = w.get_node("1")
		me.skill_tree.visible = true
		w.gold["1"] = 50
		for i in 3:
			w.request_buy.rpc_id(1, "Blink")
		w.request_buy.rpc_id(1, "ArrowSwap")
	if f == 180:
		root.get_texture().get_image().save_png("/tmp/skilltree.png")
		print("[SHOT] saved /tmp/skilltree.png")
		quit()
	return false
