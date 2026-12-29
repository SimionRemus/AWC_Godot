# DEV ONLY, not shipped. Renders the skill icon SVGs with Godot's own SVG renderer into /tmp/icon_sheet.png
# (top row of each pair: normal icon, bottom row: NotImplemented variant), to check them without the editor.
# Run: dev/agent_test.sh script res://dev/icon_sheet.gd
extends SceneTree

func _initialize():
	var dir := "res://_Assets/UI/SkillIcons/"
	var names: Array = []
	for n in DirAccess.get_files_at(dir):
		if n.ends_with(".svg"):
			names.append(n)
	names.sort()
	var cols := 13
	var px := 96
	var rows := int(ceil(names.size() / float(cols)))
	var sheet := Image.create(cols * px, rows * 2 * px, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.15, 0.15, 0.15))
	for i in names.size():
		var x: int = (i % cols) * px
		var y: int = (i / cols) * 2 * px
		for v in 2:
			var path: String = dir + ("" if v == 0 else "NotImplemented/") + names[i]
			var img := Image.new()
			img.load_svg_from_string(FileAccess.get_file_as_string(path), 1.4)
			img.convert(Image.FORMAT_RGBA8)
			sheet.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(x + 3, y + v * px + 3))
	sheet.save_png("/tmp/icon_sheet.png")
	print("[icons] ", names.size(), " icons -> /tmp/icon_sheet.png")
	quit()
