extends Node3D
## Столярка и латунь собираются один раз. На каждый материал одна поверхность.
const WOOD := preload("res://textures/servant_wood_basecolor.jpg")
const GRAIN := preload("res://textures/pbr/rusty_metal_03_arm_2k.jpg")
var batches := {}
var basis_frame := Transform3D.IDENTITY
var cube := BoxMesh.new()
var flat := QuadMesh.new()
var dark := Color("281e1a")
var honey := Color("885431")
var bronze := Color("bf8c4c")
var green := Color("274542")
var iron := Color("36342e")
var _mats := {}


func _mat(col: Color, metal := 0.0) -> StandardMaterial3D:
	if _mats.has(col):
		return _mats[col]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metal
	m.roughness = 0.46
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(1.2,0.8,1.2)
	m.roughness_texture = GRAIN
	if col in [dark,honey]:
		m.albedo_texture = WOOD
		m.albedo_color = Color("c6916a") if col == honey else Color("835847")
		m.normal_enabled = true
		m.normal_texture = preload("res://textures/servant_wood_normal.jpg")
		m.normal_scale = 0.68
		m.uv1_scale = Vector3(1.3,0.32,1.3)
	elif col in [iron,bronze]:
		m.metallic = 0.73
		m.roughness = 0.62
		m.albedo_texture = GRAIN
	_mats[col] = m
	return m


func _part(mesh: PrimitiveMesh, xf: Transform3D, mat: Material) -> void:
	if not batches.has(mat):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(mat)
		batches[mat] = st
	batches[mat].append_from(mesh,0,basis_frame*xf)


func _box(pos: Vector3, size: Vector3, col: Color, tilt := 0.0) -> void:
	_part(cube,Transform3D(Basis(Vector3.BACK,tilt).scaled_local(size),pos),_mat(col))


func _rod(a: Vector3,b: Vector3,r: float,col: Color,top := -1.0) -> void:
	var c := CylinderMesh.new()
	c.radial_segments = 12
	c.rings = 0
	c.height = a.distance_to(b)
	c.bottom_radius = r
	c.top_radius = top if top >= 0 else r
	_part(c,Transform3D(Basis(Quaternion(Vector3.UP,a.direction_to(b))),(a+b)*0.5),_mat(col))


func _ball(pos: Vector3, radii: Vector3, col: Color) -> void:
	var s := SphereMesh.new()
	s.radial_segments = 16
	s.rings = 9
	_part(s,Transform3D(Basis.from_scale(radii*2),pos),_mat(col))


func _rim(p: Vector3,w: float,h: float,r: float,z: float,col: Color) -> void:
	for k in [-1,1]:
		_box(p+Vector3(k*(w+r)*0.5,0,0),Vector3(r,h+2*r,z),col)
		_box(p+Vector3(0,k*(h+r)*0.5,0),Vector3(w,r,z),col)


func _frame(p: Vector3,w: float,h: float,texture: Texture2D) -> void:
	_box(p,Vector3(w+0.078,h+0.078,0.035),dark)
	_rim(p+Vector3.BACK*0.024,w+0.036,h+0.036,0.022,0.023,honey)
	_rim(p+Vector3.BACK*0.022,w,h,0.007,0.015,bronze)
	if texture:
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = texture
		mat.albedo_color = Color("dac6a8")
		mat.roughness = 0.54
		_part(flat,Transform3D(Basis.from_scale(Vector3(w,h,1)),p+Vector3.BACK*0.019),mat)


func _solid(p: Vector3,size: Vector3) -> void:
	var b := StaticBody3D.new()
	add_child(b)
	b.transform = basis_frame.translated_local(p)
	var s := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	s.shape = box
	b.add_child(s)


func _model(scene: PackedScene,p: Vector3,yaw: float,scale_k: float) -> void:
	var m := scene.instantiate() as Node3D
	add_child(m)
	m.transform = basis_frame*Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*scale_k),p)


func setup() -> void:
	basis_frame = Transform3D(Basis(Vector3.UP,PI/2),Vector3(-1.81,0,4.46))
	_rack()
	basis_frame.origin.z = 1.78
	_model(preload("res://models/attic/attic_trunk.glb"),Vector3(0,0.005,0.32),0.045,1.0)
	_solid(Vector3(0,0.255,0.32),Vector3(0.91,0.52,0.52))
	_frame(Vector3(0,1.47,0.04),0.41,0.53,preload("res://textures/portrait_stepan.png"))
	_frame(Vector3(0.48,1.68,0.036),0.23,0.29,preload("res://textures/portrait_vera.png"))
	_frame(Vector3(0.48,1.25,0.036),0.18,0.24,preload("res://textures/portrait_anya.png"))
	basis_frame = Transform3D(Basis(Vector3.UP,-PI/2),Vector3(1.81,0,1.79))
	_frame(Vector3(0,1.36,0.047),0.80,1.62,null)
	_rim(Vector3(0,1.36,0.057),0.89,1.71,0.032,0.05,dark)
	_box(Vector3(0,2.265,0.076),Vector3(1.026,0.05,0.14),honey)
	_box(Vector3(0,0.465,0.098),Vector3(1.04,0.051,0.21),honey)
	_box(Vector3(0,2.237,0.092),Vector3(0.972,0.009,0.061),bronze)
	_frame(Vector3(1.17,1.64,0.044),0.34,0.47,preload("res://textures/photo_vera_small.png"))
	_frame(Vector3(2.55,1.84,0.044),0.48,0.34,preload("res://textures/attic_photo.png"))
	basis_frame = Transform3D(Basis(Vector3.UP,PI),Vector3(0,0,5.855))
	_entry()
	basis_frame = Transform3D.IDENTITY
	_pendant()
	# Разделяем по материалам, избегаем сотен отдельных вызовов отрисовки.
	for mat in batches:
		var mi := MeshInstance3D.new()
		mi.mesh = batches[mat].commit()
		if mat == shade:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	batches.clear()

func _rack() -> void:
	for i in 10:
		_box(Vector3((i-4.5)*0.145,1.197,0.023),Vector3(0.133,1.62,0.052),honey if i%3 else dark)
	_box(Vector3(0,2.045,0.17),Vector3(1.6,0.066,0.43),dark)
	_box(Vector3(0,2.03,0.39),Vector3(1.62,0.014,0.018),bronze)
	for i in [-2,-1,0,1,2]:
		var c := Vector3(i*0.303,1.88,0.062)
		_ball(c,Vector3(0.035,0.054,0.011),bronze)
		_rod(c,c+Vector3(0,-0.058,0.096),0.011,bronze)
		_rod(c+Vector3(0,-0.058,0.096),c+Vector3(0,0.021,0.133),0.012,bronze)
		_ball(c+Vector3(0,0.021,0.133),Vector3.ONE*0.019,bronze)
	for y in [0.12,0.405]:
		_box(Vector3(0,y,0.205),Vector3(1.51,0.046,0.41),honey)
		_box(Vector3(0,y-0.028,0.382),Vector3(1.46,0.027,0.031),dark)
	for i in [-1,1]:
		_box(Vector3(i*0.69,0.2,0.206),Vector3(0.05,0.4,0.373),dark)
		_rod(Vector3(i*0.62,1.79,0.04),Vector3(i*0.62,2.02,0.31),0.018,iron)
	_solid(Vector3(0,0.87,0.203),Vector3(1.48,1.74,0.4))
	_model(preload("res://models/attic/shoes/shoes.gltf"),Vector3(-0.43,0.004,0.586),0.31,0.54)
	_model(preload("res://models/attic/shoes/shoes.gltf"),Vector3(0.31,0.144,0.25),-0.28,0.65)
	# Фетровая шляпа и старая дорожная коробка на антресоли.
	_ball(Vector3(-0.36,2.097,0.198),Vector3(0.202,0.018,0.173),iron)
	_rod(Vector3(-0.36,2.09,0.2),Vector3(-0.36,2.214,0.2),0.134,iron,0.112)
	_rod(Vector3(-0.36,2.10,0.2),Vector3(-0.36,2.138,0.2),0.135,dark,0.129)
	_box(Vector3(0.29,2.18,0.17),Vector3(0.48,0.2,0.33),green)
	_box(Vector3(0.29,2.27,0.17),Vector3(0.496,0.042,0.344),iron)
	for i in [-1,1]:
		_box(Vector3(0.29+0.157*i,2.18,0.175),Vector3(0.023,0.224,0.35),dark)
	_coat(-0.3,1.31,0.475,Color("28262a"))
	_coat(0.306,0.91,0.357,Color("6c2920"))


# Спинка, полы с запахом и пустые рукава строятся по сечениям со складками.
func _coat(x: float, length: float, width: float, color: Color) -> void:
	var wool := _mat(color)
	wool.roughness_texture = null
	wool.roughness = 0.98
	wool.metallic_specular = 0.13
	wool.rim_enabled = true
	wool.rim = 0.065
	wool.normal_enabled = true
	wool.normal_texture = preload("res://textures/pbr/rusty_metal_03_nor_gl_2k.jpg")
	wool.normal_scale = 0.64
	wool.uv1_scale = Vector3.ONE*2.6
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(wool)
	var start := 0
	for side in [0,-1,1]:
		var sleeve: bool = side != 0
		for j in 33:
			var t := j/32.0
			var shoulders := smoothstep(-0.018,0.135,t)
			var drape := smoothstep(0.15,0.94,t)
			var radius := width*(0.126+0.315*shoulders+0.076*drape)
			var span := width*(0.19+0.36*shoulders+0.077*sin(PI*t))
			if sleeve:
				radius = width*(0.055+0.082*shoulders-0.034*drape)
			for i in 49:
				var a := i*TAU/48
				var wave := 0.082*sin(7*a+1.03*t)+0.053*sin(4*a-1.6*t)+0.034*sin(12*a-0.7*t)+0.029*sin(15*a+1.6*sin(8*t))
				var dx := x+radius*sin(a)*(1.0+wave)+0.019*sin(3.71*t+0.45)
				var dy := 1.856-length*t+0.012*sin(5*a+4*x)*drape
				var dz := 0.196+0.047*sin(t*PI)+cos(a)*(0.062+0.055*shoulders)*(1.0+wave*1.68)
				if sleeve:
					dx += side*(span-0.048)
					dy = 1.81-length*t*0.68
					dz = 0.193+0.12*t+cos(a)*radius*(1.18+wave+0.088*sin(33*t+sin(3*a)))
				else:
					dz -= 0.012*exp(-pow(minf(a,TAU-a)*24.0,2.0))
				st.add_vertex(Vector3(dx,dy,dz))
				if j>0 and i>0:
					var k := start+j*49+i
					for idx in [k-50,k,k-1,k-50,k-49,k]:
						st.add_index(idx)
		start += 33*49
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.transform = basis_frame
	add_child(mi)
	var collar := color.lightened(0.017)
	for side in [-1,1]:
		_lapel(Vector3(x,1.825,0.275),side,width,collar)
		_ball(Vector3(x+0.042*side,1.827,0.201),Vector3(0.078,0.055,0.088),collar)
		_rod(Vector3(x+side*width*0.27,1.85-length*0.655,0.319),Vector3(x+side*width*0.389,1.88-length*0.64,0.291),0.009,collar)
	for j in 4:
		var t := 0.31+0.119*j
		var wave := 0.082*sin(1.03*t)-0.053*sin(1.6*t)-0.034*sin(0.7*t)+0.029*sin(1.6*sin(8*t))
		var pos := Vector3(x+0.019*sin(3.71*t+0.45),1.855-length*t,0.313+0.047*sin(t*PI)+wave*0.197)
		_ball(pos,Vector3(0.012,0.012,0.009),bronze)


func _lapel(p: Vector3,side: float,width: float,col: Color) -> void:
	var mat := _mat(col)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness_texture = null
	mat.roughness = 0.94
	mat.metallic_specular = 0.1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	for v in [Vector3(0.12,0,0),Vector3(0.32,-0.18,0.08),Vector3(0.17,-0.22,0.147),
			Vector3(0.298,-0.237,0.119),Vector3(0.025,-0.788,0.236),Vector3(0.04,-0.252,0.166)]:
		st.add_vertex(p + Vector3(v.x*side*width,v.y*width,0.426*v.z))
	for k in [0,1,2,0,2,5,2,3,4,2,4,5]:
		st.add_index(k)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.transform = basis_frame
	add_child(mi)

func _entry() -> void:
	# Наличник, фрамуга с рифлёным стеклом, узкая полоска света у порога.
	for side in [-1,1]:
		_box(Vector3(0.512*side,0.975,0),Vector3(0.095,1.95,0.12),honey)
		_box(Vector3(0.556*side,0.977,0.06),Vector3(0.022,1.95,0.036),dark)
		_box(Vector3(0.476*side,0.976,0.064),Vector3(0.012,1.95,0.012),bronze)
	_box(Vector3(0,1.95,0.022),Vector3(1.18,0.109,0.154),dark)
	_rim(Vector3(0,2.177,0.022),0.968,0.358,0.078,0.093,honey)
	_box(Vector3(0,2.456,0.055),Vector3(1.22,0.066,0.166),dark)
	_box(Vector3(0,2.418,0.064),Vector3(1.162,0.015,0.124),bronze)
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://shaders/foyer_glass.gdshader")
	glass.set_shader_parameter("wear",GRAIN)
	_part(flat,Transform3D(Basis.from_scale(Vector3(0.981,0.367,1)),Vector3(0,2.177,0.035)),glass)
	for i in range(-2,3):
		var x := i*0.192
		for side in [-1,1]:
			for h in [-1,1]:
				_rod(Vector3(x,2.177+0.174*h,0.055),Vector3(x+0.096*side,2.177,0.055),0.006,iron)
		_ball(Vector3(x,2.177,0.057),Vector3(0.021,0.021,0.008),bronze)
	_box(Vector3(0,0.009,0.022),Vector3(0.92,0.018,0.181),honey)
	# Глазок с ободком и провисающая цепочка.
	_rod(Vector3(0,1.538,-0.102),Vector3(0,1.538,0.004),0.022,bronze)
	_rod(Vector3(0,1.538,0.004),Vector3(0,1.538,0.007),0.012,iron)
	_box(Vector3(0.292,1.36,-0.025),Vector3(0.168,0.042,0.104),bronze)
	_box(Vector3(0.292,1.36,0.029),Vector3(0.14,0.014,0.008),iron)
	_box(Vector3(0.49,1.36,0.08),Vector3(0.04,0.078,0.032),bronze)
	for i in 20:
		var t := i/19.0
		var link := TorusMesh.new()
		link.rings = 12
		link.ring_segments = 6
		link.outer_radius = 0.0106
		link.inner_radius = 0.0063
		var a := atan2(0.37*(2.0*t-1.0),0.237)
		var rot := Basis(Vector3.BACK,a)*Basis(Vector3.RIGHT,PI/2 if i%2==0 else 0.28)
		var origin := Vector3(0.25+0.237*t,1.364-0.37*t*(1.0-t),0.042+t*0.055)
		_part(link,Transform3D(rot.scaled_local(Vector3(1.39,1,1)),origin),_mat(bronze))
	# Старый щиток с эмалевой крышкой и тумблером. Пока часть обстановки.
	var fuse := Vector3(1.09,1.617,0.078)
	_box(fuse,Vector3(0.4,0.555,0.16),green)
	_rim(fuse+Vector3.BACK*0.084,0.354,0.507,0.019,0.022,iron)
	_box(fuse+Vector3(0,0.081,0.087),Vector3(0.21,0.133,0.015),iron)
	_box(fuse+Vector3(0,0.081,0.097),Vector3(0.166,0.09,0.015),Color("9c906a"))
	# Потускневшая шкала под стеклом и винты на крышке.
	var dial := fuse+Vector3(0,0.052,0.106)
	for i in 17:
		var a := lerpf(-1.13,1.13,i/16.0)
		var dir := Vector3(sin(a),cos(a),0)
		_rod(dial+dir*0.067,dial+dir*(0.055 if i%4==0 else 0.062),0.001,iron)
	_rod(dial,dial+Vector3(-0.047,0.033,0.001),0.0021,dark)
	_ball(dial,Vector3.ONE*0.005,bronze)
	for x in [-0.155,0.155]:
		for y in [-0.221,0.221]:
			_ball(fuse+Vector3(x,y,0.084),Vector3.ONE*0.006,bronze)
	for i in 5:
		_box(fuse+Vector3(0,-0.123-i*0.02,0.082),Vector3(0.222,0.008,0.014),iron)
	_rod(fuse+Vector3(0.135,0,0.09),fuse+Vector3(0.135,0,0.117),0.019,bronze)
	for k in [1.02,1.115]:
		_rod(Vector3(k,1.845,0.028),Vector3(k,2.77,0.028),0.011,iron)


func _pendant() -> void:
	_rod(Vector3(0,2.735,3),Vector3(0,2.804,3),0.061,dark,0.103)
	_rod(Vector3(0,2.54,3),Vector3(0,2.64,3),0.07,bronze,0.032)
	var shell := CylinderMesh.new()
	shell.height = 0.184
	shell.bottom_radius = 0.245
	shell.top_radius = 0.08
	shell.cap_bottom = false
	shell.cap_top = false
	shell.radial_segments = 48
	shade = StandardMaterial3D.new()
	shade.cull_mode = BaseMaterial3D.CULL_DISABLED
	shade.albedo_color = Color("e7c795")
	shade.emission_enabled = true
	shade.emission = Color("ffba62")
	_part(shell,Transform3D(Basis.IDENTITY,Vector3(0,2.489,3)),shade)
	for i in 32:
		var a := i*TAU/32
		var d := Vector3(sin(a),0,cos(a))
		var b := a+TAU/32
		var q := Vector3(sin(b),0,cos(b))
		var p := Vector3(0,2.397,3)+d*0.245
		_rod(p,Vector3(0,2.397,3)+q*0.245,0.006,bronze)
		if i%4 == 0:
			_rod(p,Vector3(0,2.581,3)+d*0.08,0.0025,bronze)

var shade: StandardMaterial3D
