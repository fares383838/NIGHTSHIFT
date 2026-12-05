extends SceneTree
const Pack := preload("res://tokyo_pack_city.gd")
const Route := preload("res://route_generator.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var city:=Pack.new()
	root.add_child(city)
	var built_at:=Time.get_ticks_msec()
	city.build()
	var initial_ms:=Time.get_ticks_msec()-built_at
	assert(city._meshes.size()==Pack.MODEL_COUNT and city.specs.size()==Pack.MODEL_COUNT)
	var original_nodes:=city.find_children("*","",true,false).size()
	var vertex_triangles:=0
	var lod_triangles:=0
	for k in Pack.MODEL_COUNT:
		var mesh:=city._meshes[k]
		var trim:=city._distance_meshes[k]
		assert(mesh.get_surface_count()==1 and trim.get_surface_count()==1)
		var aabb:=mesh.get_aabb()
		assert(absf(aabb.position.y)<.002)
		var layout:Array=city.specs[k]
		assert(absf(aabb.size.x-float(layout[1]))<.70)
		assert(absf(aabb.size.y-float(layout[2]))<.70)
		assert(absf(aabb.size.z-float(layout[3]))<.70)
		vertex_triangles+=mesh.surface_get_array_index_len(0)/3
		lod_triangles+=trim.surface_get_array_index_len(0)/3
	assert(lod_triangles<vertex_triangles)
	var total:=0
	var actuals:=0
	var editions:=[305,3196,24668057]
	var route:=Route.new()
	for seed:int in editions:
		route.reset(seed)
		for mobile:bool in [false,true]:
			var seen:={}
			var previous:=[-1,-1]
			var max_slots:=0
			for i in range(209):
				var cells:=Pack.layout(i,seed,mobile)
				assert(cells==Pack.layout(i,seed,mobile))
				var first:=[-1,-1]
				for e:Array in cells:
					var v:int=e[0]
					var p:Vector3=e[1]
					var yaw:float=e[2]
					var rect:Array=city.specs[v]
					var margin:=.5*(float(rect[1])*absf(cos(yaw))+float(rect[3])*absf(sin(yaw)))
					assert(p.x-margin>21.5 or p.x+margin< -7.5)
					seen[v]=true
					if Pack.STREET_MODELS.has(v):
						var side:=0 if p.x>0.0 else 1
						assert(previous[side]!=v)
						if first[side]<0:
							first[side]=v
						previous[side]=v
					total+=1
				assert(first[0]!=first[1])
				_check_parcels(cells,city.specs)
				city.sync(route,(i+.25)*Route.LENGTH,mobile)
				assert(city.active_slots<= (5 if mobile else 7))
				max_slots=maxi(max_slots,city.active_slots)
				assert(city.find_children("*","",true,false).size()==original_nodes)
				actuals+=1
			assert(seen.size()==Pack.MODEL_COUNT)
			print("TOKYO_PACK_POOL seed=",seed," mobile=",mobile," max_slots=",max_slots,
				" stations_km=",208*Route.LENGTH/1000.0)
	print("TOKYO_PACK_QA_OK lots=",total," pool_updates=",actuals," models=",city._meshes.size(),
		" tris_full=",vertex_triangles," tris_lod=",lod_triangles," bake_ms=",initial_ms)
	quit()

# Separating-axis test in the road anchor's plane, including each plinth.
func _check_parcels(entries:Array,specs:Array) -> void:
	for i in entries.size():
		var u:Array=entries[i]
		if u[0] in [10,11]:
			continue
		var a:Vector3=u[1]
		var size_a:Array=specs[u[0]]
		for j in range(i+1,entries.size()):
			var v:Array=entries[j]
			if v[0] in [10,11]:
				continue
			var b:Vector3=v[1]
			var size_b:Array=specs[v[0]]
			var axes_a := [Vector2.RIGHT.rotated(-u[2]),Vector2.DOWN.rotated(-u[2])]
			var axes_b := [Vector2.RIGHT.rotated(-v[2]),Vector2.DOWN.rotated(-v[2])]
			var delta := Vector2(a.x-b.x,a.z-b.z)
			var separate:=false
			for axis:Vector2 in axes_a+axes_b:
				var ra:float=absf(axis.dot(axes_a[0]))*float(size_a[1]+5.7)*.5+absf(axis.dot(axes_a[1]))*float(size_a[3]+6.4)*.5
				var rb:float=absf(axis.dot(axes_b[0]))*float(size_b[1]+5.7)*.5+absf(axis.dot(axes_b[1]))*float(size_b[3]+6.4)*.5
				if absf(delta.dot(axis)) > ra+rb+.10:
					separate=true
					break
			assert(separate, "Intersection lots %s et %s (%s/%s)"%[u[0],v[0],a,b])
