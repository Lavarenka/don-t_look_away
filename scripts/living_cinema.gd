extends RefCounted
## Только зал. Все новые узлы и копии сеток принадлежат текущему экземпляру сцены.

static func setup(level: Node) -> void:
	for label in ["Armchair", "Sofa"]:
		for obj in level.get_node(label).find_children("*", "MeshInstance3D", true, false):
			_round_upholstery(obj)

	# Рассеянный свет ткани и два открытых края абажура.
	var lamp := level.get_node("LampTall") as Node3D
	var shade := OmniLight3D.new()
	shade.name = "LinenGlow"
	shade.position.y = 1.96
	shade.light_color = Color("ffab63")
	shade.light_energy = 0.27
	shade.light_size = 0.23
	shade.light_specular = 0.25
	shade.light_volumetric_fog_energy = 0.32
	shade.omni_range = 3.1
	lamp.add_child(shade)
	for up in [false, true]:
		var light := SpotLight3D.new()
		light.name = "CeilingWash" if up else "ReadingLight"
		light.position.y = 2.16 if up else 1.74
		light.rotation.x = PI * (0.5 if up else -0.5)
		light.light_color = Color("ffbd77")
		light.light_energy = 0.32 if up else 1.55
		light.light_size = 0.085
		light.spot_range = 1.6 if up else 3.6
		light.spot_angle = 57.0 if up else 82.0
		light.spot_angle_attenuation = 1.75
		light.light_volumetric_fog_energy = 0.48
		light.shadow_enabled = not up
		light.shadow_bias = 0.045
		light.shadow_normal_bias = 1.1
		lamp.add_child(light)
	level.tv_mat.set_shader_parameter("cinema", true)
	level.tv_light.light_size = 0.21
	level.tv_light.light_color = Color("91c5ff")
	level.tv_light.light_volumetric_fog_energy = 0.46
	level.tv_light.shadow_bias = 0.06
	level.tv_light.shadow_normal_bias = 1.25


## Одно разбиение треугольников с проекцией середины ребра на касательные
## плоскости его концов. У швов UV остаются отдельные вершины с общим положением.
static func _round_upholstery(obj: MeshInstance3D) -> void:
	var src := obj.mesh as ArrayMesh
	if not src or src.get_surface_count() != 1 or src.surface_get_primitive_type(0) != Mesh.PRIMITIVE_TRIANGLES:
		return
	var arrays := src.surface_get_arrays(0)
	if not arrays[Mesh.ARRAY_INDEX] or not arrays[Mesh.ARRAY_NORMAL] or not arrays[Mesh.ARRAY_TEX_UV]:
		return
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var faces: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var edges := {}
	var positions := {}
	var out := PackedInt32Array()
	var mids := PackedInt32Array([0, 0, 0])
	for i in range(0, faces.size(), 3):
		for j in 3:
			var a := faces[i + j]
			var b := faces[i + (j + 1) % 3]
			var key := Vector2i(mini(a,b), maxi(a,b))
			if not edges.has(key):
				edges[key] = points.size()
				var mid := (points[a] + points[b]) * 0.5
				var na := normals[a]
				var nb := normals[b]
				if not positions.has(mid):
					var shift := na * na.dot(points[a] - mid) + nb * nb.dot(points[b] - mid)
					positions[mid] = mid + shift.limit_length(0.032) * 0.34 * smoothstep(-0.1, 0.36, na.dot(nb))
				points.append(positions[mid])
				normals.append((na + nb).normalized())
				uvs.append((uvs[a] + uvs[b]) * 0.5)
			mids[j] = edges[key]
		out.append_array(PackedInt32Array([
			faces[i], mids[0], mids[2], faces[i+1], mids[1], mids[0],
			faces[i+2], mids[2], mids[1], mids[0], mids[1], mids[2]]))
	var refined := []
	refined.resize(Mesh.ARRAY_MAX)
	refined[Mesh.ARRAY_VERTEX] = points
	refined[Mesh.ARRAY_NORMAL] = normals
	refined[Mesh.ARRAY_TEX_UV] = uvs
	refined[Mesh.ARRAY_INDEX] = out
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, refined)
	mesh.regen_normal_maps()
	mesh.surface_set_material(0, src.surface_get_material(0))
	obj.mesh = mesh
