extends Node
## Только зал. Исходные FBX и общие материалы Vintage не изменяются.
const DETAIL := preload("res://shaders/living_detail.gdshader")
const VENEER := preload("res://shaders/veneer.gdshader")
const OPTICS := preload("res://scripts/living_optics.gd")
const FLOOR := preload("res://shaders/living_floor.gdshader")
const SETTINGS := preload("res://scripts/settings.gd")
var cinematic := false
var floor_mat: ShaderMaterial
var glass_mat: ShaderMaterial
var table_mat: ShaderMaterial
var cup: Node3D
var last_cup := Vector3.ZERO
var dust: GPUParticles3D
var old_dust: QuadMesh
var soft_dust: QuadMesh
var screen_gain := -1.0
var next_screen := 0.0
var tv_rest := Vector3.ZERO
const BLINK_MIN := 29.0
const BLINK_MAX := 54.0
var rng := RandomNumberGenerator.new()
var blink_wait := 0.0
var blink_time := -1.0
var reflector: Texture2D
var original_projector: Texture2D
var original_rotation: Vector3
var moons: Array[SpotLight3D] = []
var next_sway := 0.0
var aim := Vector3.ZERO
var near_gain := 1.0
var near_target := 1.0
var probe: PhysicsRayQueryParameters3D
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
	for prop in ["spot_angle", "spot_angle_attenuation", "spot_attenuation", "shadow_bias", "shadow_normal_bias", "light_volumetric_fog_energy", "light_size", "light_specular"]:
		original_beam[prop] = beam.get(prop)
	original_projector = beam.light_projector
	original_rotation = beam.rotation
	probe = PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.FORWARD, 1, [l.player.get_rid()])
	blink_wait = rng.randf_range(14.0, 25.0)
	reflector = OPTICS.reflector()
	var branches := OPTICS.twigs()
	for id in ["MoonW", "MoonE"]:
		var moon := l.get_node(id) as SpotLight3D
		moon.light_projector = branches
		# Рамы и стекло пакета отбрасывают глухую тень. Начало луча сразу за тюлем.
		var west: bool = id == "MoonW"
		moon.position = Vector3(-2.49, 1.92, -0.79) if west else Vector3(2.49, 1.92, -5.21)
		moon.look_at(Vector3(0.38, 0.20, -3.43) if west else Vector3(-1.84, 0.87, -3.58))
		moon.spot_angle = 23.0 if west else 19.0
		moon.spot_angle_attenuation = 0.78
		moon.spot_range = 6.3
		moon.light_size = 0.06
		# Оставляем рисунок веток на полу, без яркой синей пелены в воздухе.
		moon.light_volumetric_fog_energy = 0.63
		moon.light_color = Color("7194bc") if west else Color("6887a8")
		moon.shadow_normal_bias = 2.0
		moon.shadow_bias = 0.13
		moons.append(moon)
	# После Player._process: сохраняем мерцание и управление светом в сцене с телефоном.
	process_priority = 1
	_television()
	cinematic = SETTINGS.get_quality() == SETTINGS.CINEMATIC
	if cinematic:
		preload("res://scripts/living_cinema.gd").setup(l)
	_materials()
	preload("res://scripts/living_props.gd").setup(l)
	var fill := l.get_node("MoonFill") as OmniLight3D
	fill.light_energy = 0.39
	fill.omni_range = 3.8
	fill.light_color = Color("6888ab")
	dust = l.get_node("Player/Dust")
	old_dust = dust.draw_pass_1
	soft_dust = old_dust.duplicate() as QuadMesh
	soft_dust.size = Vector2(0.006, 0.006)
	var mote := old_dust.material.duplicate() as StandardMaterial3D
	mote.albedo_color = Color(0.85, 0.88, 0.90, 0.55)
	mote.disable_receive_shadows = false
	soft_dust.material = mote
	cup = l.get_node("TeaGlass")
	tv_rest = level.tv_light.position


func _reflections() -> void:
	var t: float = level.time_now
	if (t < next_screen and level.tv_on and not level.tv_scare) or (not level.tv_on and screen_gain == 0.0):
		return
	next_screen = t + 0.083
	var strength: float = level.tv_light.light_energy if level.tv_on else 0.0
	if strength != screen_gain:
		screen_gain = strength
		floor_mat.set_shader_parameter("crt_gain", strength)
		if glass_mat:
			glass_mat.set_shader_parameter("crt_gain", strength)
	# Смещаем тени при настройке. На устойчивом канале меняется только яркость.
	if level.tv_on and level.dwell < 1.5:
		var motion := Vector3(0.04 * sin(3.1*t), 0.023 * sin(4.3*t), 0.0)
		level.tv_light.position = tv_rest + motion * (1.0 - smoothstep(0.9,1.5,level.dwell))
	elif level.tv_light.position != tv_rest:
		level.tv_light.position = tv_rest


func _physics_process(_delta: float) -> void:
	if last_weight <= 0.0 or not beam.visible or level.player.frozen:
		near_target = 1.0
		return
	probe.from = cam.global_position
	probe.to = probe.from - cam.global_basis.z * 1.85
	var hit := cam.get_world_3d().direct_space_state.intersect_ray(probe)
	var dist := probe.from.distance_to(hit.position) if not hit.is_empty() else 1.85
	# У некоторых модулей потолка нет коллизии.
	if -cam.global_basis.z.y > 0.1:
		dist = minf(dist, (2.8 - probe.from.y) / -cam.global_basis.z.y)
	near_target = lerpf(0.22, 1.0, smoothstep(0.25, 1.85, dist))


## Один краткий провал напряжения. Не меняет light_on и игровую проверку видимости.
func _blink(delta: float, allowed: bool) -> float:
	if not allowed:
		blink_time = -1.0
		return 1.0
	if blink_time < 0.0:
		blink_wait -= delta
		if blink_wait > 0.0:
			return 1.0
		blink_wait = rng.randf_range(BLINK_MIN, BLINK_MAX)
		blink_time = 0.0
	blink_time += delta
	if blink_time >= 0.23:
		blink_time = -1.0
		return 1.0
	return 1.0 - 0.91 * smoothstep(0.0, 0.045, blink_time) * (1.0 - smoothstep(0.09, 0.23, blink_time))


func _light(delta: float, weight: float) -> void:
	var active: bool = not level.player.frozen and beam.visible and level.quiet_for(3.0) \
		and not level.inv.is_open and not level.note_panel.visible and not level.tv_scare \
		and level.haunts.phone_state != "ringing" and not level.hallp.holding
	# Смягчаем блик, когда за стеклом проступает лицо.
	beam.light_specular = lerpf(original_beam.light_specular,0.69,weight) * (1.0-level.tension.glass_fade())
	var gain := _blink(delta, active and weight > 0.9 and level.lamp_done and level.haunts.armed.is_empty())
	near_gain = lerpf(near_gain, near_target if active else 1.0, 1.0 - exp(-delta * 12.0))
	beam.light_energy *= lerpf(1.0, (0.54 if cinematic else 0.60) * near_gain * gain, weight)
	# Небольшое запаздывание луча. При телепорте и в катсценах луч сразу по центру.
	var forward := -cam.global_basis.z
	if not active or aim.dot(forward) < 0.7:
		aim = forward
	aim = aim.lerp(forward, 1.0 - exp(-delta * 18.0)).normalized()
	var local := cam.global_basis.inverse() * aim
	var wanted := original_rotation + Vector3(local.y, -local.x, 0).limit_length(0.13) * (0.26 * weight)
	if not beam.rotation.is_equal_approx(wanted):
		beam.rotation = wanted
	var t: float = level.time_now
	# Медленные тени веток. Не пересчитывать карты теней на каждом кадре.
	if t < next_sway or weight < 0.85:
		return
	next_sway = t + 0.10
	var sway := 0.04 * sin(t * 0.51) + 0.013 * sin(t * 1.32)
	moons[0].rotation.z = sway
	moons[1].rotation.z = -sway * 0.8


func _process(delta: float) -> void:
	var pos := cam.global_position
	var in_house := absf(pos.x) < 3.5 and pos.y > -0.25 and pos.y < 3.5
	var weight := smoothstep(-6.4, -5.6, pos.z) * (1.0 - smoothstep(0.0, 1.8, pos.z)) if in_house else 0.0
	if weight > 0.0 or (screen_gain > 0.0 and not level.tv_on):
		_reflections()
	if weight > 0.0:
		# Чашка может съехать со стола во время события.
		if table_mat and last_cup != cup.position:
			last_cup = cup.position
			table_mat.set_shader_parameter("cup_pos", cup.global_position)
		if last_weight <= 0.0:
			dust.draw_pass_1 = soft_dust
			beam.light_projector = reflector
			aim = -cam.global_basis.z
		_light(delta, weight)
	elif last_weight > 0.0:
		dust.draw_pass_1 = old_dust
		level.tv_light.position = tv_rest
		beam.light_projector = original_projector
		beam.rotation = original_rotation
		beam.light_specular = original_beam.light_specular
		near_gain = 1.0
		blink_time = -1.0
		for moon in moons:
			moon.rotation.z = 0.0
	# Дальние комнаты целиком за закрытой дверью. Восстановить обзор до её открытия.
	var entrance := in_house and pos.z >= 0.0 and pos.z <= 6.2
	var limit := minf(original_far, 14.0) if (entrance or weight > 0.0) and not level.door1_open else original_far
	if cam.far != limit and (last_weight > 0.0 or weight > 0.0 or entrance or cam.far == 14.0):
		cam.far = limit
	if weight == last_weight:
		return
	last_weight = weight
	level.grain_mat.set_shader_parameter("living", weight)
	level.grain_mat.set_shader_parameter("cinema", weight if cinematic else 0.0)
	# При переходе на другой этаж его окружение уже могло смениться.
	if level.phase not in ["attic", "floor2"]:
		env.fog_density = lerpf(original_fog.x, 0.010 if cinematic else 0.018, weight)
		env.volumetric_fog_density = lerpf(original_fog.y, 0.019 if cinematic else 0.026, weight)
	beam.spot_angle = lerpf(original_beam.spot_angle, 24.0, weight)
	beam.light_size = lerpf(original_beam.light_size, 0.047 if cinematic else 0.065, weight)
	beam.spot_angle_attenuation = lerpf(original_beam.spot_angle_attenuation, 1.35, weight)
	beam.spot_attenuation = lerpf(original_beam.spot_attenuation, 1.23, weight)
	beam.shadow_bias = lerpf(original_beam.shadow_bias, 0.055, weight)
	beam.shadow_normal_bias = lerpf(original_beam.shadow_normal_bias, 1.45, weight)
	beam.light_volumetric_fog_energy = lerpf(original_beam.light_volumetric_fog_energy, 1.6, weight)


func _materials() -> void:
	_surfaces()
	for name_in_scene in ["TVStandSoviet", "ServantSoviet", "ServantDoor", "ServantDoor2"]:
		var obj := level.get_node_or_null(name_in_scene)
		if not obj:
			continue
		for mi in obj.find_children("*", "MeshInstance3D", true, false):
			for i in mi.mesh.get_surface_count():
				var source := mi.mesh.surface_get_material(i) as Material
				if source and source.resource_name == "Glass":
					if not glass_mat:
						glass_mat = ShaderMaterial.new()
						glass_mat.shader = preload("res://shaders/living_glass.gdshader")
					mi.set_surface_override_material(i, glass_mat)
					continue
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
				if label == "TeaTable":
					table_mat = mat
				mat.set_shader_parameter("cinema", cinematic)
				mat.set_shader_parameter("lamp", label == "LampTall")
				mat.set_shader_parameter("base_tex", src.albedo_texture)
				mat.set_shader_parameter("normal_tex", src.normal_texture)
				mat.set_shader_parameter("rough_tex", src.roughness_texture)
				mat.set_shader_parameter("metal_tex", src.metallic_texture)
				mat.set_shader_parameter("fabric", fabric)
				mat.set_shader_parameter("rug", label == "Rug")
				mat.set_shader_parameter("leather", label in ["Sofa", "Armchair"] and not fabric)
				mat.set_shader_parameter("seat", "pillow" in String(mi.name))
				mat.set_shader_parameter("table", label == "TeaTable")
				mat.set_shader_parameter("porcelain", porcelain)
				mat.set_shader_parameter("teacup", label == "TeaGlass")
				mat.set_shader_parameter("brass", label == "Gramophone" and mi.name == &"gramophone")
				mat.set_shader_parameter("bakelite", label == "TV/Body")
				mat.set_shader_parameter("matte", 0.32 if porcelain or label == "LampTall" else 0.17)
				mat.set_shader_parameter("brightness", 0.67 if porcelain else (0.86 if fabric else 1.0))
				mi.set_surface_override_material(i, mat)


func _surfaces() -> void:
	var boards := ShaderMaterial.new()
	boards.shader = FLOOR
	floor_mat = boards
	boards.set_shader_parameter("cinema", cinematic)
	boards.set_shader_parameter("rug_inverse", level.get_node("Rug").global_transform.affine_inverse())
	for suffix in ["00", "01", "10", "11"]:
		for mi in level.get_node("LivingFloor" + suffix).find_children("*", "MeshInstance3D", true, false):
			var wood := mi.get_active_material(0) as StandardMaterial3D
			if wood:
				boards.set_shader_parameter("base_tex", wood.albedo_texture)
				boards.set_shader_parameter("normal_tex", wood.normal_texture)
				boards.set_shader_parameter("rough_tex", wood.roughness_texture)
				mi.set_surface_override_material(0, boards)
	# Материалы общие для нескольких стен. В шейдере проверяется сторона перегородки.
	const interior := preload("res://scripts/interior.gd")
	for label in interior.ROOMS.living.ceil + interior.ROOMS.living.walls + ["Door1Wall", "Wall11", "Wall12"]:
		for mi in level.get_node(label).find_children("*", "MeshInstance3D", true, false):
			for i in mi.mesh.get_surface_count():
				var mat := mi.get_active_material(i) as ShaderMaterial
				if mat and mat.shader in [interior.WALL_SHADER, interior.CEIL_SHADER]:
					mat.set_shader_parameter("living_finish", true)


func _television() -> void:
	var tv := level.get_node("TV") as Node3D
	level.tv_mat.set_shader_parameter("aged_tube", true)
	level.tv_light.light_size = 0.12
	level.tv_light.omni_range = 3.65
	level.tv_light.light_specular = 0.27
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
