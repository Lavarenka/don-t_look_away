extends MeshInstance3D
## Окно проекции совпадает с кромкой стекла. Ближняя плоскость отсекает стену.
const SIZE := Vector2(0.8,1.62)
var view: SubViewport
var eye: Camera3D
var player_cam: Camera3D
var interval := 0.0
var wait := 0.0
var last := Vector3.INF

func setup(cam: Camera3D,q: int) -> void:
	player_cam = cam
	var pane := QuadMesh.new()
	pane.size = SIZE
	mesh = pane
	rotation.y = -PI/2
	position = Vector3(1.741,1.36,1.79)
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	layers = 1<<18
	view = SubViewport.new()
	view.size = Vector2i(384,778) if q>=4 else (Vector2i(240,486) if q>=2 else Vector2i(160,324))
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.positional_shadow_atlas_size = 512 if q >= 4 else 0
	view.mesh_lod_threshold = 3.5
	add_child(view)
	eye = Camera3D.new()
	# Используем анимированное тело из mirror.gd. Призраки чердака и само стекло исключены.
	eye.cull_mask = 1 | (1<<17) | (1 << (preload("res://scripts/mirror.gd").BODY_LAYER - 1))
	eye.keep_aspect = Camera3D.KEEP_HEIGHT
	# В отражении исключаем вторую дорогую обработку кадра.
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.36,0.45,0.53)
	env.ambient_light_energy = 0.18
	eye.environment = env
	view.add_child(eye)
	eye.current = true
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://shaders/foyer_mirror.gdshader")
	glass.set_shader_parameter("reflection",view.get_texture())
	glass.set_shader_parameter("wear",preload("res://textures/pbr/rusty_metal_03_arm_2k.jpg"))
	material_override = glass
	interval = 1.0 / (40.0 if q>=4 else (25.0 if q>=2 else 15.0))


func _process(delta: float) -> void:
	var p := player_cam.global_position
	if not is_visible_in_tree() or p.z < -1.8 or p.z > 6.05 or absf(p.x)>1.9 or p.y < 0.0:
		return
	wait -= delta
	if wait > 0.0 and p.distance_squared_to(last)<0.0225:
		return
	var c := global_position
	# Отсекаем весь прямоугольник, даже если игрок стоит вплотную спиной к нему.
	for plane in player_cam.get_frustum():
		var radius := (absf(plane.normal.z)*SIZE.x + absf(plane.normal.y)*SIZE.y)*0.5
		if plane.distance_to(c) > radius:
			return
	var dist := c.x-p.x
	if dist < 0.04:
		return
	eye.global_position = Vector3(c.x+dist,p.y,p.z)
	eye.rotation.y = PI/2
	eye.set_frustum(SIZE.y,Vector2(p.z-c.z,c.y-p.y),dist,dist+6.2)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	wait = interval
	last = p
