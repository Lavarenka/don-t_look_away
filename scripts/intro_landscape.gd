extends Node3D
## Road coordinates are shared by the car, trees, undergrowth and wheel tracks.
const ASSETS := "res://models/forest/approach/"
var random := RandomNumberGenerator.new()
var relief := FastNoiseLite.new()


static func bend(z: float) -> float:
	return (2.85 * sin(z * .071) + .9 * sin(z * .128)) * smoothstep(-154., -118., z)


func height(x: float, z: float) -> float:
	var side := absf(x)
	var verge := smoothstep(1.9, 3.5, side)
	var hill := smoothstep(3., 10., side) * smoothstep(-253., -237., z)
	var dip := 1. - smoothstep(.07, .32, absf(absf(x - .18) - .81))
	return .018 - dip * .018 + verge * (-.16 + relief.get_noise_2d(x * 2., z * 2.) * .22) + hill * (1.24 + relief.get_noise_2d(x, z) * 1.25)


func build() -> void:
	random.seed = 509
	relief.seed = 826
	relief.frequency = .093
	relief.fractal_octaves = 3
	# Split the road into strips for camera and shadow culling.
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/intro_track.gdshader")
	for pair in [["gravel","gravelly_sand"],["duff","forest_ground_04"]]:
		mat.set_shader_parameter(pair[0], load(ASSETS + pair[1] + "_diff_1k.jpg"))
		mat.set_shader_parameter(pair[0]+"_n", load(ASSETS + pair[1] + "_nor_gl_1k.jpg"))
	for i in 11:
		var z := -292.0 + i * 30.0
		_strip(z, mat)
	_horizon()
	_scatter("grass_medium_0112", "grass_medium_01.png", 340, 2.05, 4.6, 1.1, 3.7)
	_scatter("fern_022", "fern_02.png", 46, 2.55, 5.6, .7, 2.25)
	_scatter("shrub_021", "shrub_02.png", 7, 3.45, 8., .64, 1.73)
	_scatter("rock_moss_set_012", "rock_moss_set_01_diff_1k.jpg", 6, 2.65, 6.8, .14, .74, true)


func _strip(z: float, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var columns := PackedFloat32Array()
	for i in range(-36, 37):
		var x := i * .125
		if absi(i) > 24:
			x = signf(x) * (3. + .22 * pow(absi(i) - 24, 2))
		columns.append(x)
	var width := columns.size()
	for j in 61:
		var world_z := z + j * .5
		for i in width:
			var x := columns[i]
			st.set_uv(Vector2(x, world_z))
			st.add_vertex(Vector3(bend(world_z) + x, height(x, world_z), j * .5))
			if i > 0 and j > 0:
				var k := j * width + i
				for idx in [k-width-1, k-width, k-1, k-1, k-width, k]:
					st.add_index(idx)
	st.generate_normals()
	st.generate_tangents()
	var road := MeshInstance3D.new()
	road.position.z = z
	road.mesh = st.commit()
	road.material_override = mat
	road.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(road)


func _scatter(asset: String, texture: String, count: int, lo: float, hi: float, small: float, large: float, rock := false) -> void:
	var mesh: Mesh = load(ASSETS + asset + ".obj")
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(ASSETS + texture)
	m.albedo_color = Color(.66,.65,.58)
	m.roughness = .75
	if not rock:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = .43
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	for block in 21:
		var poses: Array[Transform3D] = []
		for i in count:
			var z := random.randf_range(-266., -251.) + block * 15.
			var x := random.randf_range(lo, hi) * (-1. if i % 2 else 1.)
			# Keep both low cameras and the gate sightline clear.
			if x > 0. and absf(z + 175.) < 4. or z < -246. and x < 0. and x > -6.7 and z > -260.:
				continue
			if z < -260. and not rock and hi > 6. and absf(x) < 4.6:
				continue
			var scale_factor := random.randf_range(small, large)
			var point := Vector3(x + bend(z), height(x, z) - (.12 * scale_factor if rock else .012), z)
			poses.append(Transform3D(Basis(Vector3.UP, random.randf()*TAU).scaled(Vector3.ONE * scale_factor), point))
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = poses.size()
		for i in poses.size():
			mm.set_instance_transform(i, poses[i])
		var clump := MultiMeshInstance3D.new()
		clump.multimesh = mm
		clump.material_override = m
		clump.visibility_range_end = 36. if count > 50 else 50.
		clump.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(clump)


# Jagged tree lines behind the real canopies conceal the terrain edge.
# One unlit, fogged mesh for both ridges. No distant alpha cards or shadows.
func _horizon() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for layer in 2:
		var width := 21. + 10. * layer
		for side in [-1.,1.]:
			var last := Vector3.ZERO
			for i in 1601:
				var z := -298. + i * .205
				var x: float = width * side + bend(z)
				var peak := 4. + layer * 5. + 2.6 * sin(z*.126+side) + 2. * sin(z*.38)
				peak += maxf(0.,4.8-absf(float(i % 14)-7.)*.97)*(.76+.24*cos(z))
				var point := Vector3(x, peak+random.randf_range(-.75,.75),z)
				if i > 0:
					var a := Vector3(last.x,-2.,last.z)
					var b := Vector3(x,-2.,z)
					for vert in [a,b,last,last,b,point]:
						st.add_vertex(vert)
				last = point
	var ridges := MeshInstance3D.new()
	ridges.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(.021,.034,.042)
	ridges.material_override = mat
	ridges.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ridges)
