extends SceneTree
# DEV ONLY. Rebuilds every ProtonScatter node of Stage_1.tscn and writes the cache file.
func _initialize() -> void:
	# Delete the old cache first: the ScatterCache node restores it on load and a stale restore
	# makes full_rebuild() return early (seen 2026-12-30: Trees kept old positions).
	var abs_path := ProjectSettings.globalize_path("res://Stage_1_cache.res")
	if FileAccess.file_exists(abs_path):
		DirAccess.remove_absolute(abs_path)
	await process_frame
	var st: Node3D = load("res://Scenes/Stage_1.tscn").instantiate()
	root.add_child(st)
	for i in 5:
		await physics_frame
	var cache: ProtonScatterCache = st.find_children("*", "ProtonScatterCache", true, false)[0]
	cache.dbg_disable_thread = true
	var scatters := st.find_children("*", "ProtonScatter", true, false)
	for s in scatters:
		s.dbg_disable_thread = true
		var t0 := Time.get_ticks_msec()
		s.full_rebuild()
		await s.build_completed
		print("[REBUILD] ", s.name, " transforms=", s.transforms.list.size() if s.transforms else -1, " ms=", Time.get_ticks_msec() - t0)
	cache.update_cache()
	await process_frame
	await process_frame
	print("[CACHE] saved ", cache.cache_file, " size ", FileAccess.get_file_as_bytes(cache.cache_file).size())
	quit()
