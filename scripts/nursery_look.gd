extends Node3D
## Свет и декорации детской. Существующие узлы игрушек остаются целями событий.
const FOREST := preload("res://textures/nursery_wood.png")
const HARE := preload("res://textures/nursery_hare.png")
const FLOOR := preload("res://shaders/nursery_floor.gdshader")
const VINTAGE := preload("res://scripts/vintage.gd")
var level: Node
var moon_w: SpotLight3D
var moon_e: SpotLight3D
var fill: OmniLight3D
var night: OmniLight3D
var spill: OmniLight3D
var star_mat: StandardMaterial3D
var skies: Array[StandardMaterial3D] = []
var mobile: Node3D
var elapsed := 0.0
var power := 1.0
var last_weight := -1.0
var walnut := _mat("39231b",0.58)
var gold := _mat("a77a46",0.48,0.65)


func setup(l: Node) -> void:
	level = l
	moon_w = l.get_node("MoonNW")
	moon_e = l.get_node("MoonNE")
	fill = l.get_node("NursFill")
	night = l.get_node("NightLight")
	_moon(moon_w, Vector3(-4.22,2.69,-20.13), Vector3(-2.4,1.53,-21.0))
	_moon(moon_e, Vector3(4.25,2.34,-21.12), Vector3(2.4,1.52,-21.6))
	fill.position = Vector3(0.14,2.12,-21.83)
	fill.light_color = Color("95b6cf")
	fill.light_specular = 0.35
	fill.light_volumetric_fog_energy = 0.22
	fill.omni_attenuation = 0.72
	night.position = Vector3(-0.29,1.38,-23.48)
	night.omni_range = 3.05
	night.light_color = Color("ff8838")
	night.light_specular = 0.32
	night.light_volumetric_fog_energy = 0.26
	night.light_size = 0.075
	night.shadow_normal_bias = 1.4
	# Отражение от светлых откосов. Без дополнительной карты теней.
	spill = OmniLight3D.new()
	spill.position = Vector3(1.35,1.62,-20.44)
	spill.light_color = Color("91bbd1")
	spill.light_specular = 0.28
	spill.omni_range = 3.15
	spill.light_volumetric_fog_energy = 0.12
	add_child(spill)
	_window(-1,-21.0,"WindowNW","NCurtainW")
	_window(1,-21.6,"WindowNE","NCurtainE")
	_floor()
	_toys()
	_picture()
	_lantern()
	_mobile()
	_desk()
	_light()


func _moon(light: SpotLight3D, origin: Vector3, opening: Vector3) -> void:
	light.position = origin
	light.look_at(opening)
	light.light_color = Color("92bddd")
	light.spot_range = 8.0
	light.spot_angle = 23.0
	light.light_size = 0.075
	light.light_specular = 0.54
	light.shadow_bias = 0.08
	light.shadow_normal_bias = 1.15
	light.light_volumetric_fog_energy = 1.45


func _process(delta: float) -> void:
	var pos: Vector3 = level.player.cam.global_position
	var weight := 0.0
	if level.phase == "nursery" and pos.y > -0.5:
		weight = 1.0 - smoothstep(-18.72,-17.65,pos.z)
	if weight != last_weight:
		level.grain_mat.set_shader_parameter("nursery",weight)
		last_weight = weight
	if level.phase != "nursery":
		return
	elapsed += delta
	mobile.rotation.y = 0.19 * sin(elapsed*0.42) + 0.08*sin(elapsed*0.73)
	if power == 1.0:
		_light()


func _light() -> void:
	# Облако и затемнение в прятках не пишут одновременно в один источник.
	var cloud := 1.0 - 0.43 * pow(maxf(0.0,sin(elapsed*0.159-0.8)),4.0)
	var moon := cloud * power
	moon_w.light_energy = 10.5 * moon
	moon_e.light_energy = 6.8 * moon
	fill.light_energy = 0.48 * moon
	spill.light_energy = 0.48 * moon
	for sky in skies:
		sky.albedo_color = Color("b5d7ec") * moon
	var warmth := 0.0
	if level.phase == "nursery":
		warmth = smoothstep(0.88,1.0,power) * (0.94 + 0.035*sin(elapsed*6.4) + 0.022*sin(elapsed*9.1))
	night.light_energy = warmth * 0.66
	star_mat.emission_energy_multiplier = warmth * 3.15


func blackout() -> void:
	create_tween().tween_method(_dim,1.0,0.0,2.0).set_trans(Tween.TRANS_SINE)


func _dim(value: float) -> void:
	power = value
	_light()


func _window(side: int, z: float, window: String, curtain: String) -> void:
	var glass := level.get_node(window).find_child("glass",true,false) as MeshInstance3D
	if glass:
		var clear := _mat("91a1ab",0.37)
		clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		clear.albedo_color.a = 0.105
		clear.metallic_specular = 0.17
		glass.material_override = clear
		glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sky := _mat("000000",1.0)
	sky.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sky.albedo_texture = FOREST
	sky.metallic_specular = 0
	if side > 0:
		sky.uv1_scale.x = -1.0
		sky.uv1_offset.x = 1.0
	skies.append(sky)
	var woods := QuadMesh.new()
	woods.size = Vector2(3.7,3.7)
	var outside := _piece(self,woods,sky,Vector3(side*3.02,1.55,z+0.22*side))
	outside.rotation.y = -side*PI/2
	for m in level.get_node(curtain).find_children("*","MeshInstance3D",true,false):
		if not m.visible: continue
		var fabric := m.get_active_material(0) as ShaderMaterial
		if fabric:
			fabric.set_shader_parameter("sway",0.55)
			if not fabric.get_shader_parameter("tulle"):
				fabric.set_shader_parameter("has_nrm",true)
				fabric.set_shader_parameter("tile",0.47)


func _floor() -> void:
	var parquet := ShaderMaterial.new()
	parquet.shader = FLOOR
	for id in ["00","01","10","11"]:
		for m in level.get_node("NursFloor"+id).find_children("*","MeshInstance3D",true,false):
			var src := m.get_active_material(0) as StandardMaterial3D
			if src:
				parquet.set_shader_parameter("boards", src.albedo_texture)
				parquet.set_shader_parameter("grooves", src.normal_texture)
				parquet.set_shader_parameter("varnish", src.roughness_texture)
				m.set_surface_override_material(0,parquet)


func _toys() -> void:
	for key in ["NBear","NRockChair/NDoll","NDuck","NHorse","NCarpet"]:
		for m in level.get_node(key).find_children("*","MeshInstance3D",true,false):
			var src := m.get_active_material(0) as StandardMaterial3D
			if not src: continue
			var fabric := src.duplicate() as StandardMaterial3D
			fabric.emission_enabled = false
			fabric.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
			fabric.metallic_specular = 0.21
			if key == "NBear" or key.ends_with("NDoll"):
				fabric.albedo_color = Color("ceaa85") if key == "NBear" else Color("c7bbae")
				fabric.roughness = 0.93
				fabric.metallic = 0
			m.set_surface_override_material(0, fabric)
	# Покрывало на 0.436 м. Разворачиваем саму модель мордочкой по +Z для _face.
	var bear := level.get_node("NBear") as Node3D
	bear.position.y = 0.642
	for part in bear.get_children():
		if part is Node3D:
			part.transform = Transform3D(Basis(Vector3.UP,PI/2),Vector3.ZERO) * part.transform
	bear.rotation.y = 0.82
	var doll := level.get_node("NRockChair/NDoll") as Node3D
	doll.position += Vector3(0,-0.05,0.09)
	doll.rotation.y = -0.75


static func _mat(tint: String, rough: float, metal := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(tint)
	mat.roughness = rough
	mat.metallic = metal
	return mat


static func _piece(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m


static func _box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	return _piece(parent,shape,mat,pos)


static func _rod(parent: Node3D, pos: Vector3, r: float, h: float, mat: Material) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.radial_segments = 12
	shape.top_radius = r
	shape.bottom_radius = r
	shape.height = h
	return _piece(parent,shape,mat,pos)


func _picture() -> void:
	var frame := Node3D.new()
	add_child(frame)
	frame.position = Vector3(-1.37,2.035,-23.950)
	frame.rotation.z = -0.027
	_box(frame,Vector3.ZERO,Vector3(1.13,0.784,0.045),walnut)
	_box(frame,Vector3(0,0,0.024),Vector3(1.055,0.71,0.006),gold)
	var sheet := QuadMesh.new()
	sheet.size = Vector2(1.03,0.687)
	var paper := _mat("e2d4ba",0.94)
	paper.albedo_texture = HARE
	paper.metallic_specular = 0.13
	_piece(frame,sheet,paper,Vector3(0,0,0.028))
	for side in [-1,1]:
		_box(frame,Vector3(0,0.373*side,0.03),Vector3(1.13,0.026,0.023),walnut)
		_box(frame,Vector3(0.545*side,0,0.03),Vector3(0.027,0.72,0.023),walnut)


## Складки бумажной звезды ловят свет под разными углами.
static func _star(points: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in points*2:
		var a := PI*k/points
		var b := PI*(k+1)/points
		var p := Vector3(sin(a),cos(a),0)*(1.0 if k%2==0 else 0.45)
		var q := Vector3(sin(b),cos(b),0)*(0.45 if k%2==0 else 1.0)
		st.set_color(Color.WHITE if k%2==0 else Color("bd9476"))
		st.add_vertex(Vector3(0,0,0.32))
		st.add_vertex(p)
		st.add_vertex(q)
	st.generate_normals()
	return st.commit()


func _lantern() -> void:
	var pos := Vector3(-0.27,1.42,-23.78)
	var brass := _rod(self,pos-Vector3(0,0,0.065),0.068,0.115,gold)
	brass.rotation.x = PI/2
	star_mat = _mat("bd6329",0.83)
	star_mat.vertex_color_use_as_albedo = true
	star_mat.emission_enabled = true
	star_mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	star_mat.emission = Color("ffedb9")
	star_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var shape := _star(7)
	_piece(self,shape,gold,pos).scale = Vector3(0.19,0.19,0.14)
	_piece(self,shape,star_mat,pos+Vector3(0,0,0.009)).scale = Vector3.ONE*0.174


func _mobile() -> void:
	mobile = Node3D.new()
	add_child(mobile)
	mobile.position = Vector3(1.43,2.40,-22.72)
	var cord := _mat("4f3626",0.76)
	var paper := _mat("f1d4a4",0.91)
	paper.vertex_color_use_as_albedo = true
	paper.cull_mode = BaseMaterial3D.CULL_DISABLED
	_rod(mobile,Vector3(0,0.2,0),0.004,0.4,cord)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.311
	ring.outer_radius = 0.323
	ring.rings = 36
	ring.ring_segments = 8
	_piece(mobile,ring,gold,Vector3.ZERO)
	var star := _star(5)
	for i in 6:
		var a := i*TAU/6.0
		var d: float = [0.32,0.50,0.20,0.42,0.25,0.54][i]
		var hook := Vector3(cos(a),0,sin(a))*0.317
		_rod(mobile,hook-Vector3.UP*d*0.5,0.0016,d,cord)
		var charm := _piece(mobile,star,paper,hook-Vector3.UP*d)
		charm.scale = Vector3.ONE*(0.068+0.012*(i%3))
		charm.rotation = Vector3(0,sin(a*2.0)*1.1-0.35,a*0.17)


func _desk() -> void:
	# Книги лежат на краю стола за пределами второго рисунка.
	var y := 0.93
	for i in 3:
		var book := (load("res://models/vintage/book_%d.fbx" % (i+1)) as PackedScene).instantiate() as Node3D
		add_child(book)
		VINTAGE.apply(book)
		book.rotation = Vector3(PI/2,0.13-0.12*i,0)
		book.scale = Vector3.ONE*0.54
		var mesh := book.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
		var bounds := mesh.global_transform * mesh.get_aabb()
		book.position = Vector3(2.13,y,-19.407)-Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
		y += bounds.size.y
	var pencil_colors := ["a44426","d1903e","41687e","46644f","462839"]
	_rod(self,Vector3(1.712,0.993,-18.53),0.048,0.128,_mat("574432",0.52,0.48))
	_rod(self,Vector3(1.712,1.057,-18.53),0.05,0.005,gold)
	for k in 5:
		var paint := _mat(pencil_colors[k],0.72)
		var a := k*TAU/5
		var pencil := _rod(self,Vector3(1.712+cos(a)*0.02,1.048,-18.53+sin(a)*0.02),0.005,0.18+0.016*(k%3),paint)
		pencil.rotation.z = -0.21*cos(a)
		pencil.rotation.x = 0.19*sin(a)
		var tip := CylinderMesh.new()
		tip.top_radius = 0.0009
		tip.bottom_radius = 0.005
		tip.height = 0.016
		tip.radial_segments = 8
		_piece(pencil,tip,_mat("cca67b",0.94),Vector3.UP*(0.098+0.008*(k%3)))
