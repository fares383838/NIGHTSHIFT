extends RefCounted
## One mesh per tile with shared material. UV2 carries the billboard radius in metres.
static func append(tool: SurfaceTool, center: Vector3, radius: float, tint: Color, safety := false) -> void:
	for uv: Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
		tool.set_color(tint.srgb_to_linear())
		tool.set_uv(uv)
		tool.set_uv2(Vector2(radius,0.68 if safety else 0.0))
		tool.add_vertex(center)
