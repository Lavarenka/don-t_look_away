extends RefCounted
## Мелкие детали без коллизий. Две сетки, без дополнительных карт теней.

static func setup(level: Node) -> void:
	var threads := SurfaceTool.new()
	threads.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1967
	_web(threads, rng, Vector3(-2.85, 2.72, -5.85), 0.68)
	_web(threads, rng, Vector3(2.85, 2.72, -0.15), -0.47)
	var silk := StandardMaterial3D.new()
	silk.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	silk.albedo_color = Color(0.63, 0.61, 0.55, 0.36)
	silk.roughness = 0.76
	_finish(level, threads, silk, "OldWebs")

	# Десертная ложка у края стола. Чашка сдвигается независимо.
	var spoon := SurfaceTool.new()
	spoon.begin(Mesh.PRIMITIVE_TRIANGLES)
	var previous: Array[Vector3] = []
	for j in 35:
		var u := float(j) / 34.0
		var bowl := sqrt(maxf(0.0, 1.0 - pow((u - 0.16) / 0.16, 2.0)))
		var width := maxf(bowl * 0.016, 0.004 + 0.004 * exp(-pow((u-0.91)*12.0, 2.0)))
		width *= smoothstep(0.0, 0.03, u) * (1.0-smoothstep(0.94,1.01,u))
		var row: Array[Vector3] = []
		for k in 9:
			var v := (k - 4.0) * 0.25
			var y := 0.009 - 0.008 * bowl*bowl * (1.0-v*v) - 0.007 * smoothstep(0.36,0.94,u)
			row.append(Vector3((u-0.5)*0.153, y, v*width))
			if j > 0 and k > 0:
				for point in [previous[k-1],row[k-1],previous[k],previous[k],row[k-1],row[k]]:
					spoon.add_vertex(point)
		previous = row
	var silver := StandardMaterial3D.new()
	silver.albedo_color = Color("b7ab8d")
	silver.roughness = 0.33
	silver.metallic = 0.72
	var cutlery := _finish(level, spoon, silver, "Teaspoon")
	cutlery.position = Vector3(-1.13, 0.932, -4.187)
	cutlery.rotation.y = 0.16


static func _web(st: SurfaceTool, rng: RandomNumberGenerator, corner: Vector3, span: float) -> void:
	var hub := corner + Vector3(0.22*span, -0.21*absf(span), 0.18*span)
	var last := hub
	for edge in [Vector3(0, -0.81, 0), Vector3(0, -0.49, 0.43), Vector3(0, -0.15, 0.85),
			Vector3(0.15, 0, 1.0), Vector3(0.33, 0, 0.40), Vector3(0.74, 0, 0.19),
			Vector3(1.0, -0.16, 0), Vector3(0.46, -0.49, 0), Vector3(0, -0.81, 0)]:
		var anchor: Vector3 = corner + Vector3(edge.x*span,edge.y*absf(span),edge.z*span)
		_fibre(st, hub, anchor, 0.014, 0.00165)
		if last != hub:
			for i in range(1, 7):
				if rng.randf() < 0.21:
					continue
				var f := i * 0.13
				_fibre(st, hub.lerp(last,f), hub.lerp(anchor,f+rng.randf_range(-0.042,0.042)), 0.008*f, 0.001)
		last = anchor


static func _fibre(st: SurfaceTool, a: Vector3, b: Vector3, slack: float, width: float) -> void:
	var side := (b-a).cross(Vector3(1,-1,1)).normalized() * width
	var prev := a
	for i in range(1, 6):
		var u := i * 0.2
		var pt := a.lerp(b,u) + Vector3.DOWN * (4.0*u*(1.0-u)*slack)
		for v in [prev-side,prev+side,pt-side,pt-side,prev+side,pt+side]:
			st.add_vertex(v)
		prev = pt


static func _finish(level: Node, st: SurfaceTool, mat: StandardMaterial3D, label: String) -> MeshInstance3D:
	st.index()
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = label
	mi.mesh = st.commit()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 7.0
	level.add_child(mi)
	return mi
