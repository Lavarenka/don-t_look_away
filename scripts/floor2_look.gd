extends Node3D
## Отделка не меняет столкновения и интерактивные предметы.
const SURFACE = preload("res://shaders/f2_surface.gdshader")
const WALL = preload("res://shaders/f2_wall.gdshader")
const PBR := "res://textures/pbr/"
const PLASTER := "plastered_wall_04"
const OAK := "old_wooden_floor_01"
const RUST := "rusty_metal_03"
const SETTINGS = preload("res://scripts/settings.gd")

var level: Node
var batches := {}
var lamps := []
var iron: StandardMaterial3D
var brass: StandardMaterial3D
var oak: ShaderMaterial
var damask: ShaderMaterial
var elapsed := 0.0
var quality := 0

func setup(l: Node) -> void:
	level = l
	name = "SecondFloorFinish"
	set_process(false)
	for i in 4:
		l.get_node("F2Photo%d" % i).hide()
	l.get_node("Floor2/LandBulb").hide()
	visible = false

func _finish(shader: Shader, kind: int) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("finish",kind)
	mat.set_shader_parameter("patina",load(PBR+RUST+"_diff_2k.jpg"))
	return mat

func _surface(id: String, kind: int) -> ShaderMaterial:
	var mat := _finish(SURFACE,kind)
	mat.set_shader_parameter("base_tex",load(PBR+id+"_diff_2k.jpg"))
	mat.set_shader_parameter("relief",load(PBR+id+"_nor_gl_2k.jpg"))
	mat.set_shader_parameter("arm",load(PBR+id+"_arm_2k.jpg"))
	return mat

func _paper(kind: int, atlas: Texture2D = null) -> ShaderMaterial:
	var mat := _finish(WALL,kind)
	mat.set_shader_parameter("wall",atlas if atlas else load("res://models/vintage/tex/walls_basecolor.jpg"))
	mat.set_shader_parameter("wall_norm",load("res://models/vintage/tex/walls_normal.jpg"))
	mat.set_shader_parameter("paper",load("res://models/bedroom/bedroom_vera_Image_12.png"))
	mat.set_shader_parameter("relief",load(PBR+PLASTER+"_nor_gl_2k.jpg"))
	return mat

func _rooms() -> void:
	var boards := _surface(OAK,0)
	var ceiling := _surface(PLASTER,1)
	damask = _paper(0)
	for part in level.get_children():
		var key := String(part.name)
		if not key.begins_with("F2"): continue
		for mi in part.find_children("*","MeshInstance3D",true,false):
			if "Floor" in key: mi.material_override = boards
			elif "Ceil" in key: mi.material_override = ceiling
			elif mi.name == "wall" or mi.name == "wall_default": mi.material_override = damask
	var stair_wall := _paper(1)
	oak = _surface(OAK,2)
	for mi in level.get_node("Floor2").get_children():
		if mi is MeshInstance3D:
			var key := String(mi.name)
			if key.begins_with("Step") or key.begins_with("Stringer"): mi.material_override = oak
			elif key.begins_with("Shaft") or key.begins_with("LandS"): mi.material_override = stair_wall
	var bath_paper := _paper(2,load("res://models/bathroom/bathroom_22.jpg"))
	for mi in level.bath.room.find_children("*","MeshInstance3D",true,false):
		var key := String(mi.name)
		if key.begins_with("Selling_top"): mi.material_override = ceiling
		elif key.begins_with("Wall_") and key.ends_with("_Wall_Trim_0"): mi.material_override = bath_paper
		elif key.begins_with("Floor tile"):
			var tile: StandardMaterial3D = mi.get_active_material(0).duplicate()
			tile.roughness = .48
			tile.metallic = 0.0
			mi.material_override = tile
	var bedroom: Node = level.bedroom.root
	bedroom.find_child("FrontSide_2",true,false).material_override = boards
	var paper: MeshInstance3D = bedroom.find_child("FrontSide_12",true,false)
	paper.material_override = _paper(2,paper.get_active_material(0).albedo_texture)

func _metal(tint: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = load(PBR+RUST+"_diff_2k.jpg")
	m.normal_enabled = true
	m.normal_texture = load(PBR+RUST+"_nor_gl_2k.jpg")
	m.normal_scale = .36
	m.metallic = .58
	m.roughness = .43
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE*1.9
	return m

# Сводим неподвижные детали в одну сетку на материал.
func _append(mesh: PrimitiveMesh, at: Vector3, mat: Material, basis := Basis.IDENTITY) -> void:
	if not batches.has(mat):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		batches[mat] = st
	batches[mat].append_from(mesh,0,Transform3D(basis,at))

func _box(at: Vector3, size: Vector3, mat: Material) -> void:
	var m := BoxMesh.new()
	m.size = size
	_append(m,at,mat)

func _rod(a: Vector3, b: Vector3, radius: float, mat: Material, end := -1.0) -> void:
	var m := CylinderMesh.new()
	m.height = a.distance_to(b)
	m.bottom_radius = radius
	m.top_radius = end if end >= 0.0 else radius
	m.radial_segments = 24 if radius > .04 else 12
	m.rings = 0
	_append(m,(a+b)*.5,mat,Basis(Quaternion(Vector3.UP,(b-a).normalized())))

func _staircase() -> void:
	for i in range(1,16):
		var c: Vector3 = level.get_node("Floor2/Step%d" % i).global_position
		_box(c+Vector3(0,-.106,-.08),Vector3(.907,.198,.032),oak)
		var nose := c+Vector3(0,.011,.096)
		_rod(nose-Vector3.RIGHT*.454,nose+Vector3.RIGHT*.454,.018,oak)
		for side in [-1,1]:
			var stud := c+Vector3(side*.374,.03,.048)
			_rod(stud,stud+Vector3.UP*.002,.006,iron)
	for side in [-1,1]:
		var start := Vector3(3.+side*.424,-.105,-30.68)
		var run := Vector3(0,-2.36,-1.888)
		_rod(start,start+run,.029,oak)
		for t in [.04,.43,.94]:
			var pt: Vector3 = start+run*t
			var knee := pt+Vector3.DOWN*.084
			_rod(knee,pt,.012,brass)
			_rod(knee,knee+Vector3.RIGHT*(side*.081),.012,brass)
			_rod(knee+Vector3.RIGHT*(side*.065),knee+Vector3.RIGHT*(side*.079),.037,iron)
			_rod(pt-run*.006,pt+run*.006,.032,brass)
	# Вытянутый теневой шов и двухступенчатый карниз.
	for z in [-36.67,-34.33]:
		_box(Vector3(0,-.716,z),Vector3(9.08,.061,.082),oak)
		_box(Vector3(0,-.751,z),Vector3(9.08,.017,.067),brass)
		_box(Vector3(0,-.651,z),Vector3(9.08,.07,.101),oak)
	_rod(Vector3(-4.55,-.615,-35.51),Vector3(4.55,-.615,-35.51),.009,iron)
	for x in range(-4,5):
		_box(Vector3(x,-.619,-35.51),Vector3(.018,.025,.036),brass)

func _pendant(top: Vector3, watts: float, range_m: float, shadow: bool) -> void:
	var socket := top+Vector3.DOWN*.29
	_rod(socket,top,.009,iron)
	_rod(top-Vector3.UP*.048,top,.04,iron,.106)
	_rod(top-Vector3.UP*.019,top,.104,brass)
	_rod(socket,socket+Vector3.UP*.092,.046,iron,.031)
	for i in 3:
		var collar := socket+Vector3.UP*(.014+i*.015)
		_rod(collar,collar+Vector3.UP*.006,.047,brass)
	var rim := socket-Vector3.UP*.079
	_rod(rim,socket,.176,iron,.045)
	_rod(rim-Vector3.UP*.007,rim,.18,brass)
	var bulb := MeshInstance3D.new()
	var glass := SphereMesh.new()
	glass.radius = .043
	glass.height = .105
	bulb.mesh = glass
	var glow := StandardMaterial3D.new()
	glow.emission_enabled = true
	glow.emission = Color(1.,.594,.245)
	glow.albedo_color = Color(.62,.55,.42)
	bulb.material_override = glow
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bulb)
	bulb.position = rim-Vector3.UP*.033
	var light := OmniLight3D.new()
	add_child(light)
	light.position = bulb.position-Vector3.UP*.10
	light.light_color = Color(1.,.619,.352)
	light.omni_range = range_m
	light.light_energy = watts
	light.omni_attenuation = 1.36
	light.shadow_enabled = shadow and quality >= 2
	light.shadow_bias = .04
	light.shadow_normal_bias = .035
	light.light_volumetric_fog_energy = .55
	light.light_size = .055
	lamps.append({"light":light,"glow":glow,"watts":watts,"timeout":randf_range(3.,7.),"dip":0.0})

func leave_handprints() -> void:
	damask.set_shader_parameter("contact_map",preload("res://textures/witness/contact.jpg"))
	damask.set_shader_parameter("wet_hands",true)

func enter() -> void:
	level.grain_mat.set_shader_parameter("upstairs",1.)
	prepare()

func prepare() -> void:
	if lamps.is_empty():
		quality = SETTINGS.get_quality()
		_rooms()
		iron = _metal(Color(.27,.36,.45))
		brass = _metal(Color(.84,.78,.62))
		_staircase()
		_pendant(Vector3(3,-.61,-33.38),.85,3.3,true)
		_pendant(Vector3(-1.58,-.61,-35.51),1.23,4.45,true)
		_pendant(Vector3(2.73,-.61,-35.51),.31,3.06,false)
		for mat in batches:
			var detail := MeshInstance3D.new()
			detail.mesh = batches[mat].commit()
			detail.material_override = mat
			add_child(detail)
		batches.clear()
		var fill: OmniLight3D = level.get_node("F2Fill")
		fill.position = Vector3(-.25,-1.42,-35.72)
		fill.light_color = Color(.36,.56,.79)
		fill.light_energy = .53
		fill.light_specular = .28
	level.get_node("AChandelier").hide()
	visible = true
	set_process(true)

func slam() -> void:
	lamps[0].dip = .73
	lamps[0].timeout = 5.8

func _process(delta: float) -> void:
	if level.phase not in ["floor2","attic"]:
		level.grain_mat.set_shader_parameter("upstairs",0.)
		visible = false
		level.get_node("AChandelier").show()
		set_process(false)
		return
	elapsed += delta
	for i in lamps.size():
		var lamp: Dictionary = lamps[i]
		var light: OmniLight3D = lamp.light
		var dist := light.position.distance_to(level.player.global_position)
		light.visible = dist < 8.5
		if not light.visible: continue
		lamp.timeout -= delta
		if lamp.timeout <= 0.:
			lamp.timeout = randf_range(6.2,13.6)
			lamp.dip = randf_range(.36,.68)
		lamp.dip = maxf(0.,lamp.dip-delta)
		var power := 1.+.032*sin(14.*elapsed+i)+.018*sin(23.4*elapsed)
		var t: float = lamp.dip
		if t > 0.:
			power *= 1.-.94*smoothstep(.01,.095,t)*(1.-smoothstep(.21,.26,t)+smoothstep(.32,.39,t))
		light.light_energy = lamp.watts*power
		lamp.glow.emission_energy_multiplier = power*(1.5 if i==2 else 3.2)
