# DEV ONLY, not shipped. Times the same UPnP discover call that Scripts/UPNP.gd makes at startup.
#   ~/Applications/Godot-4.7.2/Godot_v4.7.2-stable_linux.x86_64 --headless --path . -s res://dev/time_upnp.gd
extends SceneTree
func _initialize():
	var t = Time.get_ticks_msec()
	var u = UPNP.new()
	var r = u.discover(2000, 2, "InternetGatewayDevice")
	print("T upnp discover ms: ", Time.get_ticks_msec() - t, " result=", r)
	quit()
