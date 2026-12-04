extends RefCounted
## Fixed GPU batches attached once to the voyage ring; no nodes, materials or
## meshes are built on the driving path. Seeded logical layouts stay identical
## across quality profiles; quality only adjusts visibility and shadow distance.

const Deck = preload("res://miami_voyage_deck.gd")
const Hut = preload("res://south_beach_assets/lifeguard.gd")
const Club = preload("res://south_beach_assets/club.gd")
const Promenade = preload("res://south_beach_assets/promenade.gd")
const Coast = preload("res://south_beach_assets/coast_props.gd")
const WATER_LEVEL := -3.8
const BOARDWALK_SPAN := 8.0
const WALL_SPAN := 10.0
const SPECS := {
	"lifeguard": Vector2i(4,1),
	"lounge": Vector2i(4,1),
	"loungers": Vector2i(4,2),
	"palms": Vector2i(3,3),
	"yacht": Vector2i(3,2),
	"boardwalk": Vector2i(3,3),
	"wall": Vector2i(3,30),
	"lamp": Vector2i(3,10),
	"bench": Vector2i(3,8),
	"volleyball": Vector2i(3,1),
	"shrubs": Vector2i(3,10),
}
var slots: Array[Dictionary] = []
var _prototypes: Dictionary = {}
var _tiles: Array[Node3D] = []
var _next_marks: Dictionary = {}
var _mobile := false
var _low := false

func key_for(kind: String, variant: int) -> String:
	return "%s/%d" % [kind, posmod(variant, SPECS[kind].x)]

func prototype(kind: String, variant: int) -> Mesh:
	return _prototypes.get(key_for(kind,variant)) as Mesh

func prepare(tiles: Array[Node3D]) -> void:
	if not slots.is_empty():
		return
	_tiles = tiles
	for name: String in SPECS:
		for variant in int(SPECS[name].x):
			var assembly: Node3D
			match name:
				"lifeguard":
					assembly = Hut.new()
					assembly.configure(variant)
				"lounge","loungers":
					assembly = Club.new()
					assembly.configure(variant,name=="loungers")
				"palms","yacht":
					assembly = Coast.new()
					assembly.configure(name,variant)
				_:
					assembly = Promenade.new()
					assembly.configure(name,variant,WALL_SPAN if name=="wall" else BOARDWALK_SPAN)
			assembly.hide()
			tiles[0].add_child(assembly)
			var model := assembly.get_child(0) as MeshInstance3D
			assert(model != null and model.mesh != null, "Missing beach prototype.")
			_prototypes[key_for(name,variant)] = model.mesh
			assembly.free()
	for tile in tiles:
		var dressing := Node3D.new()
		dressing.name = "SouthBeach"
		tile.add_child(dressing)
		var groups := {}
		for key: String in _prototypes:
			var kind := key.get_slice("/",0)
			var group := MultiMesh.new()
			group.mesh = _prototypes[key]
			group.transform_format = MultiMesh.TRANSFORM_3D
			group.instance_count = SPECS[kind].y
			group.visible_instance_count = 0
			var item := MultiMeshInstance3D.new()
			item.name = key.replace("/","_")
			item.multimesh = group
			_apply_budget(item,kind)
			dressing.add_child(item)
			groups[key] = item
		slots.append({"index": -2147483648,"poses":[],"batches":groups,"active":{},"root":dressing})

func set_mobile(enabled: bool, low: bool) -> void:
	if _mobile == enabled and _low == low:
		return
	_mobile=enabled
	_low=low
	for state in slots:
		for key: String in state["batches"]:
			_apply_budget(state["batches"][key],key.get_slice("/",0))

func _apply_budget(node: MultiMeshInstance3D,kind: String) -> void:
	var graphic_silhouette := kind in ["palms","lifeguard","lounge"]
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if graphic_silhouette and not _mobile else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if kind == "yacht":
		node.visibility_range_end = 685.0 if _low else 1000.0
	elif graphic_silhouette:
		node.visibility_range_end = 335.0 if _low else (490.0 if _mobile else 670.0)
	elif kind in ["wall","boardwalk","lamp"]:
		node.visibility_range_end = 300.0 if _low else (425.0 if _mobile else 590.0)
	else:
		node.visibility_range_end = 225.0 if _low else (360.0 if _mobile else 495.0)
	node.visibility_range_end_margin = 29.0

func fit(slot: int,index: int,plan: Array[Dictionary],warp: Callable,chapter_offset: float,chapter_length: float,deck: MeshInstance3D) -> void:
	var state: Dictionary = slots[slot]
	for key: String in state["active"]:
		state["batches"][key].multimesh.visible_instance_count = 0
	var poses: Array = state["poses"]
	poses.clear()
	_next_marks.clear()
	state["active"].clear()
	state["index"] = index
	var root: Node3D = state["root"]
	root.visible = not plan.is_empty()
	if plan.is_empty():
		return
	var world_from_tile := _tiles[slot].global_transform
	var tile_from_world := world_from_tile.affine_inverse()
	for row: Dictionary in plan:
		var kind: String = row["kind"]
		var key := key_for(kind,int(row["variant"]))
		var group: MultiMesh = state["batches"][key].multimesh
		var amount := int(_next_marks.get(key,0))
		assert(amount < group.instance_count, "Coastal slot budget exhausted for " + key)
		if amount >= group.instance_count:
			continue
		var station: float = row["at"]
		var x: float = row["x"]
		var scale_factor := float(row.get("size",1.0))
		var span := float(row.get("length",BOARDWALK_SPAN))
		var yaw := float(row.get("yaw",0.0))
		var grade := Deck.coast_grade(x,chapter_offset+station,chapter_length)
		var base := Basis(Vector3.UP,yaw)
		var conform := Vector3.ZERO
		if kind == "boardwalk":
			# Model plank ends are 11cm above their feet. Ramp only by actual
			# near/far substrate slope, with no lip or discontinuity at the path.
			var landing: Vector3 = deck.coast_contact(x+span*.5,station)
			var beach: Vector3 = deck.coast_contact(x-span*.5,station)
			var land_y := Deck.coast_grade(x+span*.5,chapter_offset+station,chapter_length)
			var sand_y := Deck.coast_grade(x-span*.5,chapter_offset+station,chapter_length)
			grade = .5*(land_y+sand_y) - .110*scale_factor
			conform = (landing+beach)*.5
			conform.y -= .110*scale_factor
			base = Basis(Vector3.BACK,atan2(land_y-sand_y,span)).scaled_local(Vector3(span/BOARDWALK_SPAN,1.0,1.0))
		elif kind != "yacht":
			conform = deck.coast_contact(x,station)
			if kind == "wall":
				base = Basis.IDENTITY.scaled_local(Vector3(1.0,1.0,span/WALL_SPAN))
			elif kind not in ["lamp","bench"]:
				# A shallow shear conforms every plinth or multiple feet to
				# sand cross-fall without pitching the vertical huts or trunks.
				var gx: float = (Deck.coast_grade(x+1.6,chapter_offset+station,chapter_length)-Deck.coast_grade(x-1.6,chapter_offset+station,chapter_length))/3.2
				var gz: float = (Deck.coast_grade(x,chapter_offset+station-2.0,chapter_length)-Deck.coast_grade(x,chapter_offset+station+2.0,chapter_length))*.25
				base = Basis(Vector3(1.0,gx,0.0),Vector3.UP,Vector3(0.0,gz,1.0))*base
		if kind == "wall" or kind == "boardwalk":
			base = base.scaled_local(Vector3(1.0,scale_factor,1.0))
		else:
			base = base.scaled_local(Vector3.ONE*scale_factor)
		var pose: Transform3D = warp.call(Transform3D(base, Vector3(x,grade,-station)))
		if kind=="yacht":
			# Whole boat is level with the real flat water plane, even through
			# a route origin jump or on a banked stretch of road.
			var world_pose := world_from_tile * pose
			world_pose.origin.y = WATER_LEVEL
			var forward := world_pose.basis.z.slide(Vector3.UP).normalized()
			world_pose.basis = Basis(Vector3.UP,atan2(forward.x,forward.z)).scaled_local(Vector3.ONE*scale_factor)
			pose = tile_from_world*world_pose
			grade = WATER_LEVEL
		else:
			pose.origin = conform
		group.set_instance_transform(amount,pose)
		_next_marks[key] = amount+1
		var record := row.duplicate()
		record["grade"] = grade
		record["transform"] = pose
		record["batch_key"] = key
		record["batch_instance"] = amount
		poses.append(record)
	for key: String in _next_marks:
		var amount := int(_next_marks[key])
		state["active"][key] = amount
		state["batches"][key].multimesh.visible_instance_count = amount
