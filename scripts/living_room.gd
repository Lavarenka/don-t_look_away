extends Node
## Только зал. Исходные FBX и общие материалы Vintage не изменяются.
const DETAIL := preload("res://shaders/living_detail.gdshader")
const VENEER := preload("res://shaders/veneer.gdshader")
var level: Node
var cam: Camera3D
var beam: SpotLight3D
var env: Environment
var original_far: float
var original_fog: Vector2
var original_beam: Dictionary
var last_weight := -1.0


func setup(l: Node) -> void:
	level = l
	cam = l.player.cam
	beam = l.player.flash
	env = l.get_node("WorldEnvironment").environment
	original_far = cam.far
	original_fog = Vector2(env.fog_density, env.volumetric_fog_density)
	for prop in ["spot_angle", "spot_angle_attenuation", "spot_attenuation", "shadow_bias", "shadow_normal_bias", "light_volumetric_fog_energy"]:
		original_beam[prop] = beam.get(prop)
	# После Player._process: сохраняем мерцание и управление светом в сцене с телефоном.
	process_priority = 1
	_materials()
	_television()
	l.get_node("MoonFill").light_energy = 0.43


func _process(_delta: float) -> void:
	var pos := cam.global_position
	var in_house := absf(pos.x) < 3.5 and pos.y > -0.25 and pos.y < 3.5
	var weight := smoothstep(-6.4, -5.6, pos.z) * (1.0 - smoothstep(0.0, 1.8, pos.z)) if in_house else 0.0
	if weight > 0.0:
		beam.light_energy *= lerpf(1.0, 0.82, weight)
	# Дальние комнаты целиком за закрытой дверью. Восстановить обзор до её открытия.
	var limit := minf(original_far, 14.0) if weight > 0.0 and not level.door1_open else original_far
	if cam.far != limit and (last_weight > 0.0 or weight > 0.0):
		cam.far = limit
	if weight == last_weight:
		return
	last_weight = weight
	level.grain_mat.set_shader_parameter("living", weight)
	# При переходе на другой этаж его окружение уже могло смениться.
	if level.phase not in ["attic", "floor2"]:
		env.fog_density = lerpf(original_fog.x, 0.018, weight)
		env.volumetric_fog_density = lerpf(original_fog.y, 0.026, weight)
	beam.spot_angle = lerpf(original_beam.spot_angle, 29.0, weight)
	beam.spot_angle_attenuation = lerpf(original_beam.spot_angle_attenuation, 0.83, weight)
	beam.spot_attenuation = lerpf(original_beam.spot_attenuation, 0.98, weight)
	beam.shadow_bias = lerpf(original_beam.shadow_bias, 0.055, weight)
	beam.shadow_normal_bias = lerpf(original_beam.shadow_normal_bias, 1.45, weight)
	beam.light_volumetric_fog_energy = lerpf(original_beam.light_volumetric_fog_energy, 1.6, weight)


func _materials() -> void:
	for name_in_scene in ["TVStandSoviet", "ServantSoviet", "ServantDoor", "ServantDoor2"]:
		var obj := level.get_node_or_null(name_in_scene)
		if not obj:
			continue
		for mi in obj.find_children("*", "MeshInstance3D", true, false):
			for i in mi.mesh.get_surface_count():
				var mat := mi.get_active_material(i) as ShaderMaterial
				if mat and mat.shader == VENEER:
					mat.set_shader_parameter("living_wood", true)
					mat.set_shader_parameter("clearcoat_k", 0.6)
					mat.set_shader_parameter("rough_k", 1.16)
	for label in ["Rug", "Armchair", "Sofa", "TV/Body", "Teapot", "TeaGlass", "Gramophone", "LampTall", "TeaTable"]:
		for mi in level.get_node(label).find_children("*", "MeshInstance3D", true, false):
			var fabric: bool = label == "Rug" or "fabric" in String(mi.name)
			var porcelain: bool = label in ["Teapot", "TeaGlass"]
			for i in mi.mesh.get_surface_count():
				var src := mi.get_active_material(i) as StandardMaterial3D
				if not src or not src.albedo_texture or not src.normal_texture:
					continue
				var mat := ShaderMaterial.new()
				mat.shader = DETAIL
				mat.set_shader_parameter("base_tex", src.albedo_texture)
				mat.set_shader_parameter("normal_tex", src.normal_texture)
				mat.set_shader_parameter("rough_tex", src.roughness_texture)
				mat.set_shader_parameter("metal_tex", src.metallic_texture)
				mat.set_shader_parameter("fabric", fabric)
				mat.set_shader_parameter("bakelite", label == "TV/Body")
				mat.set_shader_parameter("matte", 0.32 if porcelain or label == "LampTall" else 0.17)
				mat.set_shader_parameter("brightness", 0.67 if porcelain else (0.86 if fabric else 1.0))
				mi.set_surface_override_material(i, mat)


func _television() -> void:
	var tv := level.get_node("TV") as Node3D
	level.tv_mat.set_shader_parameter("aged_tube", true)
	level.tv_light.light_size = 0.12
	level.tv_light.omni_range = 4.2
	level.tv_light.light_specular = 0.16
	# Сохранить узел и точку наведения для выключателя.
	tv.get_node("PowerButton").visible = false
	_panel(tv)


# Решётка, ручка настройки и клавиша питания — одна поверхность без отдельных теней.
func _panel(tv: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim := Color("90734d")
	var dark := Color("211f1d")
	var ivory := Color("e3d7ba")
	_box(st, Vector3(0, 0.041, 0.268), Vector3(0.649, 0.076, 0.012), dark)
	_box(st, Vector3(0, 0.083, 0.265), Vector3(0.651, 0.004, 0.019), rim)
	_box(st, Vector3(0, 0.037, 0.275), Vector3(0.294, 0.054, 0.004), Color("110f0e"))
	for i in 33:
		_box(st, Vector3((i - 16) * 0.0087, 0.037, 0.279), Vector3(0.0035, 0.05, 0.005), Color("75614b"))
	for i in 11:
		var a := deg_to_rad(-135.0 + i * 27.0)
		var radial := Vector3(sin(a), cos(a), 0)
		_box(st, Vector3(-0.233, 0.039, 0.276) + radial * 0.033, Vector3(0.002, 0.004, 0.002), ivory, -a)
	_dial(st, 0.029, 0.277, rim)
	_dial(st, 0.025, 0.288, dark)
	_dial(st, 0.020, 0.297, Color("867763"))
	_box(st, Vector3(-0.238, 0.052, 0.304), Vector3(0.003, 0.012, 0.002), ivory, 0.38)
	_box(st, Vector3(0.24, 0.041, 0.279), Vector3(0.065, 0.047, 0.009), rim)
	_box(st, Vector3(0.24, 0.041, 0.289), Vector3(0.055, 0.039, 0.016), Color("752a20"))
	_box(st, Vector3(0.24, 0.041, 0.298), Vector3(0.003, 0.014, 0.003), ivory)
	# Шнур выходит сзади, лежит петлёй на тумбе и уходит за неё.
	_cord(st)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.62
	mat.metallic_specular = 0.26
	mat.metallic = 0.20
	st.set_material(mat)
	var panel := MeshInstance3D.new()
	panel.name = "Controls"
	panel.mesh = st.commit()
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	panel.visibility_range_end = 10.0
	tv.add_child(panel)


func _cord(st: SurfaceTool) -> void:
	var path := Curve3D.new()
	path.add_point(Vector3(-0.24, 0.06, -0.20), Vector3.ZERO, Vector3(-0.13, -0.04, 0))
	path.add_point(Vector3(-0.352, 0.005, -0.053), Vector3(0, 0, -0.085), Vector3(0, 0, 0.085))
	path.add_point(Vector3(-0.412, 0.005, 0.064), Vector3(0.06, 0, 0), Vector3(-0.086, 0, 0))
	path.add_point(Vector3(-0.485, 0.005, -0.206), Vector3(0, 0, 0.11), Vector3(0, 0, -0.09))
	path.add_point(Vector3(-0.49, -0.07, -0.306), Vector3(0, 0.06, 0), Vector3(0, -0.18, 0))
	path.add_point(Vector3(-0.44, -0.919, -0.36))
	var segment := CylinderMesh.new()
	segment.radial_segments = 6
	segment.rings = 0
	segment.top_radius = 0.004
	segment.bottom_radius = 0.004
	var points := path.tessellate(4, 10.0)
	for i in range(1, points.size()):
		var delta := points[i] - points[i - 1]
		segment.height = delta.length() + 0.001
		var basis := Basis(Quaternion(Vector3.UP, delta.normalized()))
		_part(st, segment, Transform3D(basis, points[i - 1] + delta * 0.5), Color("241f1b"))


func _dial(st: SurfaceTool, radius: float, z: float, tint: Color) -> void:
	var dial := CylinderMesh.new()
	dial.radial_segments = 24
	dial.rings = 0
	dial.top_radius = radius * 0.95
	dial.bottom_radius = radius
	dial.height = 0.012
	_part(st, dial, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(-0.233, 0.039, z)), tint)


func _box(st: SurfaceTool, pos: Vector3, size: Vector3, tint: Color, angle := 0.0) -> void:
	var box := BoxMesh.new()
	box.size = size
	_part(st, box, Transform3D(Basis(Vector3.BACK, angle), pos), tint)


func _part(st: SurfaceTool, mesh: PrimitiveMesh, xf: Transform3D, tint: Color) -> void:
	var arrays := mesh.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for index in arrays[Mesh.ARRAY_INDEX]:
		st.set_color(tint)
		st.set_normal(xf.basis * normals[index])
		st.add_vertex(xf * vertices[index])
