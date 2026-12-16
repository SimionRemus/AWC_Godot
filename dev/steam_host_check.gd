# DEV ONLY, not shipped. Calls NetworkManager.host_steam() and waits for the lobby callback.
#   ~/Applications/Godot-4.7.2/Godot_v4.7.2-stable_linux.x86_64 --headless --path . -s res://dev/steam_host_check.gd
# Needs the Steam client running and logged in.
extends SceneTree
var f := 0
func _initialize():
	var w = load("res://Scenes/World.tscn").instantiate()
	root.add_child(w)
func _process(_d):
	f += 1
	var nm = root.get_node("NetworkManager")
	if f == 5:
		print("CHECK steam_ok=", nm.steam_ok, " calling host_steam")
		if "button" in OS.get_cmdline_user_args():
			var b = root.get_node("World/UI/CanvasLayer/PlayMenu/MarginContainer/VBoxContainer/HBoxContainer/HostLSteam_btn")
			print("CHECK emitting pressed on ", b.name)
			b.pressed.emit()
		else:
			nm.host_steam()
		print("CHECK host_steam returned")
	if f % 600 == 0:
		print("CHECK alive at ms ", Time.get_ticks_msec())
	if Time.get_ticks_msec() > 35000:
		var mp = nm.multiplayer
		print("CHECK peer=", mp.multiplayer_peer, " id=", mp.get_unique_id(), " World/1=", root.get_node_or_null("World/1"))
		quit()
	return false
