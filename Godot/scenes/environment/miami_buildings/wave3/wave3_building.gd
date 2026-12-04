extends Node3D
## Standalone building scene and the cached mesh interface for Miami's pool.
const Batch = preload("res://scenes/environment/miami_buildings/wave3/wave3_batch.gd")
const TOWER_ARCH = preload("res://scenes/environment/miami_buildings/wave3/wave3_towers.gd")
const CONDO_ARCH = preload("res://scenes/environment/miami_buildings/wave3/wave3_condos.gd")
const DECO_ARCH = preload("res://scenes/environment/miami_buildings/wave3/wave3_deco.gd")
const TOWERS := ["prism_exchange","biscayne_gate","terrace_crown","helios_spire"]
const CONDOS := ["tideline_residences","palm_terraces","marina_arc","ivory_yacht_club"]
const DECO := ["coral_radio","azur_playhouse","orchid_social","citrus_pavilion"]
static var _bakes := {}
@export var building_id := ""
@export var low_detail := false


static func baked(id: String, mobile := false) -> ArrayMesh:
	var key:=id+("_mobile" if mobile else "_pc")
	if _bakes.has(key):
		return _bakes[key]
	var module: Script
	if id in TOWERS:
		module=TOWER_ARCH
	elif id in CONDOS:
		module=CONDO_ARCH
	elif id in DECO:
		module=DECO_ARCH
	else:
		push_error("Unknown Miami III building: "+id)
		return ArrayMesh.new()
	var batch:=Batch.new(mobile)
	module.build(id,batch)
	var result:=batch.finish()
	result.resource_name=id+(" · mobile" if mobile else " · PC")
	_bakes[key]=result
	return result


func _ready() -> void:
	if building_id.is_empty():
		return
	var display_mesh:=MeshInstance3D.new()
	display_mesh.name="Architecture"
	display_mesh.mesh=baked(building_id,low_detail)
	add_child(display_mesh)
