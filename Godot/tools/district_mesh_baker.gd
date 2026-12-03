extends SceneTree
## Offline companion to build_district_towers.py. Nothing is built during a race.
const DEST := "res://scenes/environment/financial_district/"
const MODELS := ["tidal_exchange","meridian","biscayne_house","prism","azul_court","solstice"]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		quit(1)
		return
	for title: String in MODELS:
		if not bake(title,args[0].path_join(title+".json")):
			quit(1)
			return
	quit()

func bake(title: String, path: String) -> bool:
	var parts = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parts is Dictionary:
		return false
	var source := ImporterMesh.new()
	var triangles := 0
	for kind in ["stone","glass","metal","light"]:
		var part: Dictionary = parts[kind]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = PackedFloat32Array(part.v).to_byte_array().to_vector3_array()
		arrays[Mesh.ARRAY_NORMAL] = PackedFloat32Array(part.n).to_byte_array().to_vector3_array()
		arrays[Mesh.ARRAY_TEX_UV] = PackedFloat32Array(part.uv).to_byte_array().to_vector2_array()
		var colors := PackedColorArray()
		var palette := {}
		for hex: String in part.c:
			if not palette.has(hex):
				palette[hex] = Color(hex).srgb_to_linear()
			colors.append(palette[hex])
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(part.i)
		triangles += part.i.size() / 3
		source.add_surface(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},load(DEST+kind+".tres"),kind)
	source.generate_lods(60,25,[])
	var mesh := source.get_mesh()
	mesh.resource_name = title
	if ResourceSaver.save(mesh,DEST+title+".res",ResourceSaver.FLAG_COMPRESS) != OK:
		return false
	var model := MeshInstance3D.new()
	model.name = title.to_pascal_case()
	model.mesh = load(DEST+title+".res")
	var scene := PackedScene.new()
	var packed := scene.pack(model)
	model.free()
	if packed != OK or ResourceSaver.save(scene,DEST+title+".tscn") != OK:
		return false
	print(title," triangles=",triangles," bounds=",mesh.get_aabb()," surfaces=",mesh.get_surface_count()," trim_LODs=",source.get_surface_lod_count(0))
	return true
