extends RefCounted

const Visuals = preload("res://vehicle_visuals.gd")
const PIVOT := Visuals.BODY_PIVOT
const WINDOWS := {"GOLF_R": ["glass"], "BNR34": ["Material.006"], "S14": ["Material.006"], "930": ["Material.014"],
	"A45S": ["a45MAT_Glass_048"]}
const COLORS := [Color.WHITE, Color("#b78a57"), Color("#a5b5ca")]
const WINDOW_FINISH := preload("res://car_window_finish.gdshader")
const CLASSIC_RIM_MATERIALS := {
	"BNR34": ["Material.012"],
	"S14": ["Material.022"],
	"930": ["Material.002", "Material.005"],
}


static func apply(rig, info: Dictionary, setup: Dictionary, mobile_profile: int) -> void:
	if rig == null:
		return
	var body: Node3D = rig._body
	var root := body.get_node_or_null("GarageAccessories") as Node3D
	if root == null:
		root = Node3D.new()
		root.name = "GarageAccessories"
		body.add_child(root)
		root.position = -PIVOT
		_build_accessories(root, info)
	var wing: Node3D = root.get_node("Becquet")
	var plate: Label3D = root.get_node("Plaque")
	var plate_back: Node3D = root.get_node("SupportPlaque")
	var glow: MeshInstance3D = root.get_node("Lueur")
	wing.visible = setup.wing > 0
	var registration := str(setup.plate)
	if info.code == "A45S":
		var stock_wing: Node3D = body.find_child("sp_Mesh", true, false)
		if stock_wing:
			stock_wing.visible = not wing.visible
		var front: Label3D = root.get_node("PlaqueAvant")
		if registration.is_empty():
			registration = "45-20"
		front.text = "横浜  33\n" + registration
	plate.text = "横浜  33\n" + registration
	plate.visible = not registration.is_empty()
	plate_back.visible = plate.visible
	glow.visible = setup.neon > 0
	if glow.visible:
		var material := glow.material_override as StandardMaterial3D
		material.albedo_color = Color("#a05bfa80") if setup.neon == 1 else Color("#5ae8fa80")
		material.albedo_color.a = 0.18 if mobile_profile == 0 else 0.44
	var pbr := mobile_profile < 0 and not OS.has_feature("mobile") and RenderingServer.get_current_rendering_method() != "mobile"
	var old_pbr := bool(root.get_meta("pbr_finishes",false))
	var first := not root.has_meta("pbr_finishes")
	if first or pbr != old_pbr or int(root.get_meta("rims", -1)) != setup.rims or int(root.get_meta("tint", -1)) != setup.tint:
		if pbr:
			if not old_pbr and not first:
				_legacy_finishes(rig,info,{"rims":0,"tint":0})
			_nextgen_finishes(rig,info,setup,true)
		else:
			if old_pbr:
				_nextgen_finishes(rig,info,setup,false)
			_legacy_finishes(rig,info,setup)
		root.set_meta("pbr_finishes",pbr)
		root.set_meta("rims", setup.rims)
		root.set_meta("tint", setup.tint)

static func _nextgen_finishes(rig, info: Dictionary, setup: Dictionary, enabled: bool) -> void:
	var code: String = info.code
	var fleet: bool = info.get("fleet",false)
	var rims: int = clampi(int(setup.rims),0,COLORS.size()-1)
	var tinted := int(setup.tint) > 0
	var rim_cache := {}
	var glazing_cache := {}
	for wheel in rig._wheels:
		for part: MeshInstance3D in wheel.spin.find_children("*","MeshInstance3D",true,false):
			if part.mesh == null or not part.visible:
				continue
			for i in part.mesh.get_surface_count():
				var source := part.mesh.surface_get_material(i) as StandardMaterial3D
				if source == null or not _is_visible_rim(code,fleet,part,source.resource_name):
					continue
				var key := "rim_%d" % i
				if not part.has_meta(key):
					part.set_meta(key,[part.get_surface_override_material(i)])
				if not enabled:
					part.set_surface_override_material(i,part.get_meta(key)[0])
					continue
				if not rim_cache.has(source):
					var finish := source.duplicate() as StandardMaterial3D
					# Keep the machined highlights, alloy badges and painted
					# inserts separate; preserve the real grain/normal maps.
					if rims > 0:
						finish.albedo_color = COLORS[rims].lerp(source.albedo_color,.15 if code != "930" else .28)
						if code == "A45S":
							finish.albedo_texture = null
					finish.metallic = maxf(source.metallic,.66 if rims==0 else .84)
					finish.roughness = clampf(source.roughness*.74,.145,.32)
					finish.metallic_specular = .47
					finish.clearcoat_enabled = true
					finish.clearcoat = .36
					finish.clearcoat_roughness = .16
					rim_cache[source] = finish
				part.set_surface_override_material(i,rim_cache[source])

	for part: MeshInstance3D in rig._body.find_children("*","MeshInstance3D",true,false):
		if part.mesh == null:
			continue
		for i in part.mesh.get_surface_count():
			var source := part.mesh.surface_get_material(i) as StandardMaterial3D
			if source == null or source.resource_name not in (["FleetGlazing"] if fleet else WINDOWS.get(code,[])):
				continue
			var amg_front_screen := code=="A45S" and "_Base_" in part.name
			var amg_mask := code=="A45S" and "RearKit" in part.name
			if code == "A45S" and not amg_front_screen and not amg_mask:
				continue # FrontKit shares the same resource ID, but is headlamp glass.
			var key := "window_%d" % i
			if not part.has_meta(key):
				part.set_meta(key,[part.get_surface_override_material(i)])
			if not enabled:
				part.set_surface_override_material(i,part.get_meta(key)[0])
				continue
			if not amg_mask and glazing_cache.has(source):
				part.set_surface_override_material(i,glazing_cache[source])
				continue
			var film := ShaderMaterial.new()
			film.shader = WINDOW_FINISH
			film.resource_name = source.resource_name
			var strength := maxf(source.albedo_color.a,.22)
			var dye := Color("#121a26")
			if tinted and not amg_front_screen:
				strength = maxf(strength,.69)
				dye = Color("#19243a")
			else:
				dye = dye.lerp(source.albedo_color,.29)
			dye.a = clampf(strength,.20,.958)
			film.set_shader_parameter("glass_dye",dye)
			if source.albedo_texture != null:
				film.set_shader_parameter("has_pane_texture",true)
				film.set_shader_parameter("pane_texture",source.albedo_texture)
				film.set_shader_parameter("uv_scale",Vector2(source.uv1_scale.x,source.uv1_scale.y))
				film.set_shader_parameter("uv_offset",Vector2(source.uv1_offset.x,source.uv1_offset.y))
			if amg_mask:
				var from_mesh := Visuals._relative_transform(part,rig._body)
				from_mesh.origin += PIVOT
				film.set_shader_parameter("keep_lower_band",true)
				film.set_shader_parameter("vehicle_from_mesh",Projection(from_mesh))
			else:
				glazing_cache[source] = film
			part.set_surface_override_material(i,film)


static func _is_visible_rim(code: String, fleet: bool, part: MeshInstance3D, material_name: String) -> bool:
	if fleet:
		return part.name.begins_with("Rim") and "badge" not in material_name.to_lower()
	if code == "GOLF_R":
		return part.name == &"GolfMeshWheel" and material_name == "Forged Gloss Black"
	if code == "A45S":
		return "mat_tire_hub" in material_name.to_lower()
	return material_name in CLASSIC_RIM_MATERIALS.get(code,[])


static func _legacy_finishes(rig, info: Dictionary, setup: Dictionary) -> void:
	var code: String = info.code
	var fleet: bool = info.get("fleet", false)
	for wheel in rig._wheels:
		for part: MeshInstance3D in wheel.spin.find_children("*", "MeshInstance3D", true, false):
			if part.mesh == null:
				continue
			for surface in part.mesh.get_surface_count():
				var source := part.mesh.surface_get_material(surface) as StandardMaterial3D
				if source == null:
					continue
				var id := (str(part.name) + " " + source.resource_name).to_lower()
				var rim := "mat_tire_hub" in id if code == "A45S" else "rubber" not in id and "tire" not in id
				if fleet:
					rim = part.name.begins_with("Rim")
				if not rim:
					continue
				if part.name == "GolfMeshWheel" or "rim" in id or "alloy" in id or "metal" in id or part.visible:
					var key := "rim_%d" % surface
					if not part.has_meta(key):
						part.set_meta(key, [part.get_surface_override_material(surface)])
					if setup.rims == 0:
						part.set_surface_override_material(surface, part.get_meta(key)[0])
					else:
						var finish := source.duplicate() as StandardMaterial3D
						if code == "A45S":
							finish.albedo_texture = null
						finish.albedo_color = COLORS[setup.rims]
						finish.metallic = 0.82
						finish.roughness = 0.26
						part.set_surface_override_material(surface, finish)
	for part: MeshInstance3D in rig._body.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null:
			continue
		for surface in part.mesh.get_surface_count():
			var source := part.mesh.surface_get_material(surface) as StandardMaterial3D
			if source == null or source.resource_name not in (["FleetGlazing"] if fleet else WINDOWS.get(code, [])):
				continue
			if code == "A45S" and "RearKit" not in part.name:
				continue
			var key := "window_%d" % surface
			if not part.has_meta(key):
				part.set_meta(key, [part.get_surface_override_material(surface)])
			if setup.tint == 0:
				part.set_surface_override_material(surface, part.get_meta(key)[0])
			elif code == "A45S":
				var film := ShaderMaterial.new()
				film.shader = preload("res://assets/cars/amg_window_tint.gdshader")
				var from_mesh := Visuals._relative_transform(part, rig._body)
				from_mesh.origin += PIVOT
				film.set_shader_parameter("vehicle_from_mesh", Projection(from_mesh))
				part.set_surface_override_material(surface, film)
			else:
				var material := source.duplicate() as StandardMaterial3D
				material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				material.albedo_color = Color(0.075, 0.105, 0.16, 0.75)
				part.set_surface_override_material(surface, material)

static func _build_accessories(root: Node3D, info: Dictionary) -> void:
	var rear := -float(info.length) * 0.5
	var amg: bool = info.code == "A45S"
	var hatch: bool = info.code in ["A45S", "GOLF_R"]
	var deck := 1.35 if hatch else (0.98 if info.code == "930" else 0.99)
	var wing_z := -1.69 if amg else rear + 0.20
	if info.has("wing_mount"):
		deck = info.wing_mount.y
		wing_z = info.wing_mount.z
	var carbon := StandardMaterial3D.new()
	carbon.albedo_color = Color("#191c26")
	carbon.roughness = 0.26
	carbon.clearcoat_enabled = true
	var wing := Node3D.new()
	wing.name = "Becquet"
	root.add_child(wing)
	_box(wing, "Lame", Vector3(0, deck + 0.10, wing_z), Vector3(info.width * 0.74, 0.045, 0.21), carbon)
	for x: float in [-0.37, 0.37]:
		_box(wing, "Fixation", Vector3(x, deck, wing_z), Vector3(0.045, 0.20, 0.095), carbon)
	var white := StandardMaterial3D.new()
	white.albedo_color = Color("#e3e8d9")
	white.roughness = 0.79
	var plate_at := Vector3(0, 0.45 if hatch else 0.53, rear - 0.045)
	if amg:
		plate_at = Vector3(0, 0.574, -2.127)
	_box(root, "SupportPlaque", plate_at, Vector3(0.31, 0.158, 0.016), white)
	_make_plate(root, "Plaque", plate_at, false)
	if amg:
		var front_at := Vector3(0, 0.46, 2.229)
		_box(root, "SupportPlaqueAvant", front_at, Vector3(0.31, 0.158, 0.016), white)
		_make_plate(root, "PlaqueAvant", front_at, true)
	_build_neon(root, info)

static func _make_plate(root: Node3D, label: String, location: Vector3, front: bool) -> void:
	var plate := Label3D.new()
	plate.name = label
	plate.font_size = 31
	plate.pixel_size = 0.0016
	plate.outline_size = 0
	plate.modulate = Color("#1e4638")
	plate.rotation.y = 0.0 if front else PI
	plate.position = location + Vector3(0, 0, 0.010 if front else -0.010)
	root.add_child(plate)

static func _build_neon(root: Node3D, info: Dictionary) -> void:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.width = 32
	texture.height = 32
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	texture.gradient = gradient
	var neon := StandardMaterial3D.new()
	neon.albedo_texture = texture
	neon.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	neon.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	neon.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var plane := PlaneMesh.new()
	plane.size = Vector2(float(info.width) * 2.4, float(info.length) * 1.26)
	var glow := MeshInstance3D.new()
	glow.name = "Lueur"
	glow.mesh = plane
	glow.material_override = neon
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.position.y = 0.051
	root.add_child(glow)

static func _box(parent: Node3D, label: String, at: Vector3, size: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = mesh
	part.material_override = material
	part.position = at
	parent.add_child(part)

