extends SceneTree
## Inspect the actual triangles and pooled transforms after repeated ownership changes.
const Voyage = preload("res://miami_voyage.gd")
const Deck = preload("res://miami_voyage_deck.gd")
const B = Voyage.B
var failure := ""
var foundations := 0
var piers := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok and failure.is_empty():
		failure = message

## Returns the intersection with the actual streamed surface in slot coordinates.
func surface_y(deck: Deck, p: Vector3) -> float:
	var n := deck.widths.size()
	var a := p + Vector3.UP*30
	var b := p - Vector3.UP*30
	for row in Deck.STRIPS:
		for col in n-1:
			if deck.mode in [Deck.Surface.LAND,Deck.Surface.QUAY] and col==4:
				continue
			var i := row*n+col
			var v := deck.vertices
			for tri in [[i,i+n,i+1],[i+1,i+n,i+n+1]]:
				var hit = Geometry3D.segment_intersects_triangle(a,b,v[tri[0]],v[tri[1]],v[tri[2]])
				if hit!=null:
					return hit.y
	return -INF

func verify_tile(pool: Voyage, index: int) -> void:
	var slot := posmod(index,pool.tiles.size())
	var tile := pool.tiles[slot]
	var ch := pool.itinerary.chapter(index)
	var city := ch.x==B.CITY
	var urban := ch.x in [B.CITY,B.COAST,B.PORT]
	check(tile.get_meta("index")==index and tile.visible,"unpublished slot %d"%index)
	check(tile.transform.is_equal_approx(pool.itinerary.anchor(index)),"chunk origin %d"%index)
	var ground := pool.foundation_slots[slot]
	var land: Deck = pool.decks[slot][Deck.Surface.QUAY if city else Deck.Surface.LAND]
	var ramp: Deck = pool.decks[slot][Deck.Surface.RAMP]
	check(ramp.visible==city,"stale ramp")
	var order := pool.tower_order(index) if urban else PackedInt32Array()
	for lot in pool.Architecture.LOTS:
		var tower: MeshInstance3D = pool.tower_slots[slot][lot]
		check(tower.visible==urban and tower.get_parent()==tile,"stale tower")
		if not urban:
			continue
		check(tower.mesh==pool.architecture.towers[order[lot]],"stale model %d"%index)
		var slab := ground.get_instance_transform(lot)
		var bounds := tower.mesh.get_aabb()
		for x: float in [bounds.position.x,bounds.end.x]:
			for z: float in [bounds.position.z,bounds.end.z]:
				var foot := tower.transform*Vector3(x,bounds.position.y,z)
				var local := slab.affine_inverse()*foot
				check(absf(local.y-.5)<.004 and absf(local.x)<.501 and absf(local.z)<.501,"tower off footing %d"%index)
				var y := surface_y(land,foot)
				check(y<=foot.y+.025 and y>=foot.y-1.6,"foundation misses land %d"%index)
				check((tile.transform*Vector3(foot.x,y,foot.z)).y>-3.8,"submerged foundation %d"%index)
		foundations+=1
	if not city:
		return
	# Structural piers are shaped 2.15 x height x 2.00; other instances are kerbs or pads.
	for n in range(order.size(),ground.visible_instance_count):
		var pier := ground.get_instance_transform(n)
		if absf(pier.basis.x.length()-2.15)>.01:
			continue
		var base := pier*Vector3(0,-.5,0)
		var head := pier*Vector3(0,.5,0)
		var road := surface_y(ramp,head)
		check(base.y<=surface_y(land,base) and absf(road-head.y)<.8,"pier fails to span terrain and ramp %d"%index)
		piers+=1
	if index+1<ch.y+ch.z:
		var next_slot := posmod(index+1,pool.tiles.size())
		var next: Deck = pool.decks[next_slot][Deck.Surface.RAMP]
		for col in ramp.widths.size():
			var one := tile.transform*ramp.vertices[Deck.STRIPS*ramp.widths.size()+col]
			var two := pool.tiles[next_slot].transform*next.vertices[col]
			check(one.distance_to(two)<.015,"ramp seam %d"%index)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var profile := int(args[0]) if not args.is_empty() else -1
	var game := preload("res://main.gd").new()
	root.add_child(game)
	game.smoke=true
	game.set_process(false)
	game.set_physics_process(false)
	game.set_mobile_profile(profile)
	game.miami_selected=true
	game.endless_selected=true
	game._route_rng.seed=8192
	game._start()
	var pool: Voyage=game.world.segment_pool
	var count := pool.find_children("*","",true,false).size()
	var last := -1
	var seen := {}
	var sectors := {}
	var sample: Transform3D = pool.tower_slots[0][0].transform
	for index in 205:
		pool.advance(index*260.,null)
		var kind := pool.itinerary.chapter(index).x
		sectors[kind]=true
		verify_tile(pool,index)
		var slot := index%pool.tiles.size()
		for row in [pool.hotel_slots[slot],pool.tower_slots[slot]]:
			for model: MeshInstance3D in row:
				if model.visible and "miami_atelier/" in model.mesh.resource_path:
					seen[model.mesh.resource_path]=true
		var palms := 0
		for garden in pool.architecture.gardens[slot]:
			palms+=garden.multimesh.visible_instance_count
		check((palms>0)==(kind in [B.CITY,B.COAST,B.PORT]),"stale garden %d"%index)
		if kind in [B.CITY,B.COAST,B.PORT]:
			var order := pool.tower_order(index)
			check(order[0]!=last,"adjacent towers repeated")
			last=order[-1]
		if not failure.is_empty():
			break
		# Exercise partial warm-up, followed by either completion or synchronous refill.
		for tick in (90 if index%3==0 else 4):
			pool.advance(index*260.)
	pool.advance(0)
	check(seen.size()==9,"missing new models")
	check(sample.is_equal_approx(pool.tower_slots[0][0].transform),"offset drift after return")
	check(sectors.size()==5 and count==pool.find_children("*","",true,false).size(),"lost sector or growing pool")
	game.free()
	if failure.is_empty():
		print("DISTRICT_QA_OK profile=",profile," km=53.04 foundations=",foundations," piers=",piers," nodes=",count)
		quit()
	else:
		push_error(failure)
		quit(1)
