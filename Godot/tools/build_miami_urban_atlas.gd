extends SceneTree
## godot --rendering-method gl_compatibility --audio-driver Dummy --path Godot ##   --script res://tools/build_miami_urban_atlas.gd -- /path/to/generated/pngs
## A real rendering backend is required to read pixels back from Texture2DArray.
## The dummy headless backend would otherwise silently save metadata only.
const LAYERS := ["asphalt", "cement", "turf", "granite"]
const OUTPUT := "res://assets/environment/miami/urban_ground/"

func _initialize() -> void:
	if DisplayServer.get_name().to_lower()=="headless":
		push_error("Bake on a real GL display (or Xorg virtual display), not --headless.")
		quit(2)
		return
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("Provide the original generated PNG directory.")
		quit(2)
		return
	for set_kind: String in ["albedo", "nrh"]:
		var src: Array[Image] = []
		for layer: String in LAYERS:
			var item := Image.load_from_file(args[0].path_join("%s-%s.png" % [layer,set_kind]))
			if item == null or item.is_empty():
				push_error("Missing ground layer: %s-%s" % [layer,set_kind])
				quit(2)
				return
			item.convert(Image.FORMAT_RGBA8)
			item.generate_mipmaps()
			src.append(item)
		var texture := Texture2DArray.new()
		texture.resource_name = "Miami urban ground " + set_kind
		var rc := texture.create_from_images(src)
		if rc == OK:
			rc = ResourceSaver.save(texture, OUTPUT + set_kind + ".res", ResourceSaver.FLAG_COMPRESS)
		if rc != OK:
			push_error("Failed ground atlas: %s" % error_string(rc))
			quit(1)
			return
		var check := load(OUTPUT + set_kind + ".res") as Texture2DArray
		if check == null or check.get_layers()!=LAYERS.size() or not check.has_mipmaps():
			push_error("Saved array is missing whole layers or mipmaps: "+set_kind)
			quit(1)
			return
		var bytes := FileAccess.open(OUTPUT + set_kind + ".res", FileAccess.READ).get_length()
		if bytes < 100000:
			push_error("Renderer did not save array pixels: "+set_kind)
			quit(1)
			return
		print("Baked Miami ground ", set_kind, ": ", texture.get_layers(), " × ", texture.get_width(), "², ", bytes, " bytes")
	quit()
