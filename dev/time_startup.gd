# DEV ONLY, not shipped. Prints startup timings (ms since engine start).
#   ~/Applications/Godot-4.7.2/Godot_v4.7.2-stable_linux.x86_64 --path . -s res://dev/time_startup.gd
#   ... -s res://dev/time_startup.gd -- nosky   (removes the sky at runtime, file is not modified)
# Add --headless to skip rendering (then GPU/shader time is not measured).
extends SceneTree
var t_prev := 0
var frames := 0
func _initialize():
	print("T autoloads done (engine start -> script): ", Time.get_ticks_msec())
	var t0 = Time.get_ticks_msec()
	var ps = load("res://Scenes/World.tscn")
	print("T load World.tscn: ", Time.get_ticks_msec() - t0)
	var t1 = Time.get_ticks_msec()
	var w = ps.instantiate()
	print("T instantiate World: ", Time.get_ticks_msec() - t1)
	if "nosky" in OS.get_cmdline_user_args():
		var env = w.get_node("Environment/WorldEnvironment").environment
		env.sky = null
		env.background_mode = Environment.BG_CLEAR_COLOR
		print("T sky removed at runtime")
	if "noscatter" in OS.get_cmdline_user_args():
		w.get_node("Stage2").free()
		print("T Stage2 (scatter) removed")
	if "noupnp" in OS.get_cmdline_user_args():
		root.get_node("NetworkManager").upnp_node.set_script(null)
		print("T upnp script removed (an error from NetworkManager is expected)")
	root.add_child(w)
	t_prev = Time.get_ticks_msec()
func _process(_d):
	frames += 1
	var now = Time.get_ticks_msec()
	if frames <= 6:
		print("T frame ", frames, " took ms: ", now - t_prev)
	t_prev = now
	if frames == 60:
		print("T total ms since start: ", now)
		quit()
	return false
