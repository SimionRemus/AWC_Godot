# DEV ONLY, not shipped. Checks that GodotSteam loads and can reach the Steam client (Spacewar, AppID 480).
#   ~/Applications/Godot-4.7.2/Godot_v4.7.2-stable_linux.x86_64 --headless --path . -s res://dev/steam_init_check.gd
# Needs: addons/godotsteam installed, Steam client running and logged in.
extends SceneTree
func _initialize():
	if not Engine.has_singleton("Steam"):
		print("STEAM: singleton not found (addon missing or GDExtension failed to load)")
		quit()
		return
	var steam = Engine.get_singleton("Steam")
	var r = steam.steamInitEx(480, false)
	print("STEAM init result: ", r)
	if r.get("status", 1) == 0:
		print("STEAM user: ", steam.getPersonaName(), "  id: ", steam.getSteamID())
		print("STEAM logged on: ", steam.loggedOn())
	quit()
