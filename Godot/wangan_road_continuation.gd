extends RefCounted
## Scenery beyond the timing lines, joined to both carriageways in their actual road frame.

static func build(world: WanganWorld) -> void:
	var running_surface := SurfaceTool.new()
	var concrete := SurfaceTool.new()
	running_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	concrete.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sign_of_end: float in [-1.0, 1.0]:
		var station: float = 0.0 if sign_of_end < 0.0 else world.route_length
		var centre: Vector3 = world.point_at(station)
		var tangent: Vector3 = world.tangent_at(station)
		var forward := tangent.slide(Vector3.UP).normalized()
		var grade := tangent.y / maxf(0.1, tangent.slide(Vector3.UP).length())
		for span in range(168):
			var distance := 8.0 * span
			var side := forward.cross(Vector3.UP)
			var turn := 0.0145 * smoothstep(0.0, 136.0, distance) * (1.0 - smoothstep(760.0, 1140.0, distance))
			var next_forward := forward.rotated(Vector3.UP, sign_of_end * turn)
			var next_side := next_forward.cross(Vector3.UP)
			var next := centre + (next_forward + forward).normalized() * 8.0 * sign_of_end
			next.y += grade * 8.0 * sign_of_end * exp(-distance / 105.0)
			var next_station := station + sign_of_end * 8.0
			var lo: float = -world.WIDTH
			var hi: float = world.FAR_EDGE
			var corners := PackedVector3Array([centre + side * lo, centre + side * hi,
					next + next_side * hi, next + next_side * lo])
			var tex := PackedVector2Array([Vector2(lo, station), Vector2(hi, station),
					Vector2(hi, next_station), Vector2(lo, next_station)])
			for index in ([0, 2, 1, 0, 3, 2] if sign_of_end > 0.0 else [0, 1, 2, 0, 2, 3]):
				var road_normal := side.cross(next - centre) * sign_of_end
				running_surface.set_normal(road_normal.normalized())
				running_surface.set_uv(tex[index] * 0.32)
				running_surface.add_vertex(corners[index])
			var axes: Basis = world._basis((next_forward + forward).normalized())
			for offset: float in [lo - 0.25, world.OTHER_CARRIAGEWAY * 0.5, hi + 0.25]:
				var a := centre + side * offset
				var b := next + next_side * offset
				world._box("Bordure après ligne", (a + b) * 0.5 + Vector3.UP * 0.39,
					Vector3(0.52, 0.82, a.distance_to(b) + 0.025), world._concrete, axes)
			world._quad(concrete, corners[0] - Vector3.UP * 1.2, corners[0],
				corners[3], corners[3] - Vector3.UP * 1.2,
				Vector2.ZERO, Vector2.UP, Vector2.ONE, Vector2.RIGHT, -side)
			world._quad(concrete, corners[1], corners[1] - Vector3.UP * 1.2,
				corners[2] - Vector3.UP * 1.2, corners[2],
				Vector2.ZERO, Vector2.UP, Vector2.ONE, Vector2.RIGHT, side)
			var soffit := Vector3.DOWN * 1.2
			world._quad(concrete, corners[3] + soffit, corners[2] + soffit,
				corners[1] + soffit, corners[0] + soffit, Vector2.ZERO, Vector2.RIGHT,
				Vector2.ONE, Vector2.DOWN, Vector3.DOWN)
			if span % 7 == 3:
				var base := centre + side * world.OTHER_CARRIAGEWAY * 0.5
				var height: float = maxf(2.0, base.y - world._water_y)
				world._box("Pile après ligne", base - Vector3.UP * height * 0.5,
					Vector3(3.0, height, 3.3), world._concrete, axes)
				world._box("Chevêtre après ligne", base - Vector3.UP * 1.75,
					Vector3(24.7, 1.6, 3.8), world._concrete, axes)
				var head := base + Vector3.UP * 8.0
				world._beam("Mât après ligne", base, head, 0.16, world._steel)
				for arm: float in [-2.2, 2.2]:
					var tip := head + side * arm + Vector3.UP * 0.36
					world._beam("Bras après ligne", head, tip, 0.12, world._steel)
					world._box("Luminaire après ligne", tip, Vector3(0.85, 0.13, 0.45), world._lamp_glass, axes)
			centre = next
			station = next_station
			forward = next_forward
	running_surface.generate_tangents()
	world._add_surface("Chaussées au-delà du parcours", running_surface, world._asphalt)
	world._add_surface("Rives des chaussées lointaines", concrete, world._concrete)
