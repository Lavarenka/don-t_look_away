extends Node3D
## Столярка и латунь собираются один раз. На каждый материал одна поверхность.
const WOOD := preload("res://textures/servant_wood_basecolor.jpg")
const GRAIN := preload("res://textures/pbr/rusty_metal_03_arm_2k.jpg")
var batches := {}
var basis_frame := Transform3D.IDENTITY
var bevels := {}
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
	m.roughness = 0.87
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(1.2,0.8,1.2)
	m.roughness_texture = GRAIN
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	if col in [dark,honey]:
		m.albedo_texture = WOOD
		m.albedo_color = Color("c6916a") if col == honey else Color("835847")
		m.normal_enabled = true
		m.normal_texture = preload("res://textures/servant_wood_normal.jpg")
		m.normal_scale = 0.68
		m.uv1_scale = Vector3(1.3,0.32,1.3)
	elif col in [iron,bronze,green]:
		m.metallic = 0.52 if col == bronze else (0.32 if col == iron else 0.12)
		m.roughness = 0.76 if col == bronze else 0.94
		m.ao_enabled = true
		m.ao_texture = GRAIN
		m.normal_enabled = true
		m.normal_texture = preload("res://textures/pbr/rusty_metal_03_nor_gl_2k.jpg")
		m.normal_scale = 0.18 if col == green else 0.39
		m.uv1_scale = Vector3.ONE*2.2
	_mats[col] = m
	return m


func _part(mesh: Mesh, xf: Transform3D, mat: Material) -> void:
	if not batches.has(mat):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(mat)
		batches[mat] = st
	batches[mat].append_from(mesh,0,basis_frame*xf)


func _box(pos: Vector3, size: Vector3, col: Color, tilt := 0.0) -> void:
	if not bevels.has(size):
		bevels[size] = _moulding(size)
	_part(bevels[size],Transform3D(Basis(Vector3.BACK,tilt),pos),_mat(col))


# Профиль со скруглёнными гранями. Радиус в метрах, поэтому на длинных
# планках закругления такие же, как на коротких. Общие вершины по периметру.
func _moulding(size: Vector3) -> ArrayMesh:
	var ext := size*0.5
	var r := minf(0.006,0.44*ext[ext.min_axis_index()])
	var core := ext-Vector3.ONE*r
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var start := 0
	for axis in 3:
		var u := (axis+1)%3
		var v := (axis+2)%3
		for side in [-1.0,1.0]:
			for j in 4:
				for i in 4:
					var p := Vector3.ZERO
					p[axis] = side*ext[axis]
					p[u] = [-ext[u],-core[u],core[u],ext[u]][i]
					p[v] = [-ext[v],-core[v],core[v],ext[v]][j]*side
					var center := p.clamp(-core,core)
					var n := (p-center).normalized()
					st.set_normal(n)
					st.set_uv(Vector2(p[u],side*p[v]))
					st.add_vertex(center+r*n)
					if i and j:
						var k := start+j*4+i
						for idx in [k-5,k-1,k,k-5,k,k-4]:
							st.add_index(idx)
			start += 16
	st.generate_tangents()
	return st.commit()


func _rod(a: Vector3,b: Vector3,r: float,col: Color,top := -1.0) -> void:
	var c := CylinderMesh.new()
	c.radial_segments = 8 if r<0.01 else (16 if r<0.03 else 32)
	c.rings = 0
	c.height = a.distance_to(b)
	c.bottom_radius = r
	c.top_radius = top if top >= 0 else r
	_part(c,Transform3D(Basis(Quaternion(Vector3.UP,a.direction_to(b))),(a+b)*0.5),_mat(col))


func _ball(pos: Vector3, radii: Vector3, col: Color) -> void:
	var s := SphereMesh.new()
	s.radial_segments = 10 if radii.x<0.02 else 20
	s.rings = 5 if radii.x<0.02 else 11
	_part(s,Transform3D(Basis.from_scale(radii*2),pos),_mat(col))


func _rim(p: Vector3,w: float,h: float,r: float,z: float,col: Color) -> void:
	for k in [-1,1]:
		_box(p+Vector3(k*(w+r)*0.5,0,0),Vector3(r,h+2*r,z),col)
		_box(p+Vector3(0,k*(h+r)*0.5,0),Vector3(w,r,z),col)


func _frame(p: Vector3,w: float,h: float,texture: Texture2D) -> void:
	_box(p,Vector3(w+0.078,h+0.078,0.035),dark)
	_rim(p+Vector3.BACK*0.024,w+0.036,h+0.036,0.022,0.023,honey)
	_rim(p+Vector3.BACK*0.022,w,h,0.007,0.015,bronze)
	_rim(p+Vector3.BACK*0.022,w+0.017,h+0.017,0.009,0.011,dark)
	_rim(p+Vector3.BACK*0.031,w+0.071,h+0.071,0.004,0.008,bronze)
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
	_flush()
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
	for s in [-1,1]:
		var foot := Vector3(0.453*s,0.542,0.082)
		_box(foot,Vector3(0.088,0.115,0.093),dark)
		_box(foot+Vector3.UP*0.064,Vector3(0.095,0.018,0.103),honey)
		_ball(foot+Vector3.BACK*0.049,Vector3(0.024,0.024,0.007),bronze)
		_rod(Vector3(0.46*s,0.612,0.084),Vector3(0.46*s,2.211,0.084),0.009,honey)
		_box(Vector3(0.45*s,2.207,0.081),Vector3(0.093,0.053,0.078),dark)
	_box(Vector3(0,2.237,0.092),Vector3(0.972,0.009,0.061),bronze)
	_frame(Vector3(1.17,1.64,0.044),0.34,0.47,preload("res://textures/photo_vera_small.png"))
	_frame(Vector3(2.55,1.84,0.044),0.48,0.34,preload("res://textures/attic_photo.png"))
	_flush()
	basis_frame = Transform3D(Basis(Vector3.UP,PI),Vector3(0,0,5.855))
	_entry()
	_flush()
	basis_frame = Transform3D.IDENTITY
	_pendant()
	_flush()
	bevels.clear()


# Отдельные группы для стен и подвеса. Детали позади камеры отсекаются целиком.
func _flush() -> void:
	for mat in batches:
		var mi := MeshInstance3D.new()
		mi.mesh = batches[mat].commit()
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
		var buckle := Vector3(0.29+0.157*i,2.223,0.355)
		_rim(buckle,0.025,0.034,0.004,0.009,bronze)
		_rod(buckle,buckle+Vector3.UP*0.022,0.002,bronze)
		for y in [2.132,2.153,2.174]:
			_ball(Vector3(buckle.x,y,0.351),Vector3.ONE*0.003,iron)
		_box(Vector3(0.29+i*0.054,2.216,0.345),Vector3(0.019,0.029,0.017),bronze)
		_rod(Vector3(0.29+i*0.054,2.216,0.347),Vector3(0.29+i*0.043,2.181,0.369),0.007,dark)
	_rod(Vector3(0.247,2.181,0.369),Vector3(0.333,2.181,0.369),0.01,dark)
	_coat(-0.3,1.31,0.475,Color("28262a"))
	_coat(0.306,0.91,0.357,Color("6c2920"))


# Драпировка по сечениям. Лацканы, карманы, швы и пуговицы следуют
# за тем же рельефом, что и ткань, даже на коротком пальто.
var cloth: SurfaceTool
var sewn := 0
var origin_x: float
var drop: float
var span: float


func _front(a: float,t: float) -> Vector3:
	var shoulder := smoothstep(0.012,0.145,t)
	var flare := smoothstep(0.35,0.99,t)
	var w := span*(0.166+0.263*shoulder-0.057*smoothstep(0.2,0.43,t)+0.114*flare)
	var pleat := 0.011*sin(8*a+t*2.1)+0.006*sin(13*a-3*t)+0.003*sin(19*a+sin(t*7))
	var f := smoothstep(0.02,0.28,t)
	var x := origin_x+0.019*sin(t*4.7)*signf(origin_x)+sin(a)*(w+pleat*f)
	var y := 1.839-drop*t+0.011*sin(4*a+origin_x)*flare
	var hollow := exp(-absf(sin(a))*8.0)*maxf(0.0,cos(a))
	var z := 0.201+0.015*sin(PI*t)+cos(a)*(0.064+0.052*shoulder+pleat*f)
	z -= hollow*(0.044*(1.0-shoulder)+0.019*flare)
	return Vector3(x,y,z)


func _sleeve(a: float,t: float,side: float) -> Vector3:
	var bend := sin(t*PI)
	var crumple := (0.003*sin(28*t+3*cos(a))+0.005*cos(40*t+2*sin(a)))*bend
	var r := span*(0.166-0.055*t)*smoothstep(-0.02,0.12,t)+crumple
	var x := origin_x+side*span*(0.312+0.19*smoothstep(0.0,0.36,t)+0.019*bend-0.072*t*t)
	var y := 1.778-drop*0.596*t
	var z := 0.214+0.151*t+0.013*side*bend
	return Vector3(x+r*sin(a),y+0.013*cos(a+side)*t,z+r*(1.08*cos(a)+0.04*sin(5*a)))


func _patch(cols: int,rows: int,point: Callable,tone: float) -> void:
	cloth.set_color(Color(tone,tone,tone))
	for j in rows+1:
		for i in cols+1:
			var u := float(i)/cols
			var v := float(j)/rows
			cloth.set_uv(Vector2(u,v))
			cloth.add_vertex(point.call(u,v))
			if j and i:
				var k := sewn+j*(cols+1)+i
				for idx in [k-cols-2,k-cols-1,k,k-cols-2,k,k-1]:
					cloth.add_index(idx)
	sewn += (cols+1)*(rows+1)


func _coat(x: float, length: float, width: float, color: Color) -> void:
	origin_x = x
	drop = length
	span = width
	var wool := _mat(color)
	wool.roughness_texture = null
	wool.roughness = 0.96
	wool.metallic_specular = 0.19
	wool.vertex_color_use_as_albedo = true
	wool.cull_mode = BaseMaterial3D.CULL_DISABLED
	wool.rim_enabled = true
	wool.rim = 0.09
	wool.albedo_texture = preload("res://textures/linen_diff.jpg")
	wool.albedo_color = color.lightened(0.166 if x<0 else 0.132)
	wool.normal_enabled = true
	wool.normal_texture = preload("res://textures/pbr/rusty_metal_03_nor_gl_2k.jpg")
	wool.normal_scale = 0.32
	wool.uv1_scale = Vector3.ONE*3.8
	cloth = SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	cloth.set_material(wool)
	sewn = 0
	_patch(64,32,func(u,v): return _front(TAU*u,v),0.76)
	# Запах, затемнённый край и подшивка.
	_patch(6,32,func(u,v): return _front(-0.13+u*0.34,v)+Vector3.BACK*(0.004+0.005*sin(u*PI)),1.0)
	_patch(2,32,func(u,v): return _front(0.21+u*0.036,v)+Vector3.BACK*0.003,0.22)
	_patch(64,2,func(u,v): return _front(TAU*u,0.977+0.023*v)+Vector3(sin(TAU*u),0,cos(TAU*u))*0.002,0.57)
	for j in 4:
		var at := _front(0.057,0.34+0.111*j)+Vector3.BACK*0.01
		_ball(at,Vector3(0.016,0.016,0.005),iron)
		_ball(at+Vector3.BACK*0.004,Vector3(0.009,0.009,0.003),bronze)
	for side in [-1.0,1.0]:
		_patch(24,30,func(u,v): return _sleeve(TAU*u,v,side),0.88)
		_patch(24,4,func(u,v):
			var a: float = TAU*u
			return _sleeve(a,0.9+v*0.1,side)+Vector3(sin(a),0,cos(a))*0.005,0.59)
		_patch(24,3,func(u,v):
			var a: float = TAU*u
			return _sleeve(a,1.0-v*0.09,side)-Vector3(sin(a),0,cos(a))*0.006,0.14)
		# Пара наклонных клапанов карманов.
		_patch(10,4,func(u,v):
			var dir: float = u if side>0 else 1.0-u
			return _front(side*(0.32+dir*0.69),0.574-0.054*dir+v*0.047)+Vector3.BACK*(0.005+0.01*v),1.0)
		# Отложной воротник и два отворота с уступом.
		_patch(12,6,func(u,v):
			var f: float = u if side>0 else 1.0-u
			var a: float = side*(0.03+f*(0.93-0.24*v))
			return _front(a,v*0.117)+Vector3(0,0.028*(1.0-v),0.016+0.048*sin(v*PI)+0.028*v),1.0)
		_patch(8,16,func(u,v):
			var f: float = u if side>0 else 1.0-u
			var a: float = side*(0.02+f*(0.79-0.74*v))
			return _front(a,0.088+v*0.235+0.036*f*(1.0-v))+Vector3.BACK*(0.012+0.022*(1.0-v)+0.012*sin(f*PI)),0.99)
		_rod(Vector3(x,1.848,0.178),Vector3(x+side*width*0.38,1.726,0.178),0.012,honey)
	_rod(Vector3(x,1.827,0.177),Vector3(x,1.882,0.177),0.005,bronze)
	cloth.generate_normals()
	cloth.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = cloth.commit()
	mi.transform = basis_frame
	add_child(mi)
	cloth = null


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
	for k in [-1,1]:
		_screw(Vector3(0.292+k*0.077,1.36,0.028),0.005)
		_screw(Vector3(0.49,1.36+0.029*k,0.096),0.006)
	_rod(Vector3(0.25,1.36,0.032),Vector3(0.25,1.36,0.045),0.008,iron)
	_ball(Vector3(0.25,1.36,0.045),Vector3.ONE*0.009,bronze)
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
	_panel()


func _screw(pos: Vector3,r: float) -> void:
	_ball(pos,Vector3(r,r,r*0.53),bronze)
	_box(pos+Vector3.BACK*r*0.49,Vector3(r*1.7,r*0.24,0.0009),iron,sin(pos.y*47.0+pos.x*5.0))


func _panel() -> void:
	var fuse := Vector3(1.09,1.617,0.078)
	_box(fuse,Vector3(0.4,0.555,0.16),green)
	_rim(fuse+Vector3.BACK*0.084,0.354,0.507,0.019,0.022,iron)
	_box(fuse+Vector3(0,0.081,0.087),Vector3(0.21,0.133,0.015),iron)
	_box(fuse+Vector3(0,0.081,0.097),Vector3(0.166,0.09,0.015),Color("9c906a"))
	_rim(fuse+Vector3(0,0.081,0.104),0.165,0.089,0.006,0.013,bronze)
	_rim(fuse+Vector3(0,0.081,0.098),0.182,0.107,0.008,0.012,iron)
	for k in [-1,1]:
		var hinge := fuse+Vector3(-0.189,0.146*k,0.096)
		_rod(hinge-Vector3.UP*0.043,hinge+Vector3.UP*0.043,0.012,iron)
		_rod(hinge-Vector3.UP*0.016,hinge+Vector3.UP*0.016,0.013,bronze)
		# Фарфоровые пробки, ребристые головки и тёмные смотровые окна.
		var cap := fuse+Vector3(k*0.052-0.035,-0.044,0.082)
		var ivory := Color("9a8a71")
		_rod(cap,cap+Vector3.BACK*0.021,0.051,iron,0.046)
		_rod(cap+Vector3.BACK*0.019,cap+Vector3.BACK*0.028,0.043,bronze)
		_rod(cap+Vector3.BACK*0.028,cap+Vector3.BACK*0.067,0.039,ivory,0.035)
		for i in 16:
			var a := TAU*i/16
			var rib := Vector3(sin(a),cos(a),0)
			_rod(cap+rib*0.036+Vector3.BACK*0.032,cap+rib*0.033+Vector3.BACK*0.063,0.004,ivory)
		_rod(cap+Vector3.BACK*0.067,cap+Vector3.BACK*0.07,0.013,iron)
		_ball(cap+Vector3.BACK*0.071,Vector3(0.009,0.009,0.003),Color("59271e"))
	# Рычажок в утопленном гнезде.
	var switch := fuse+Vector3(0.103,-0.044,0.089)
	_box(switch,Vector3(0.052,0.079,0.019),iron)
	_rim(switch+Vector3.BACK*0.011,0.042,0.071,0.005,0.008,bronze)
	_rod(switch,switch+Vector3(0,-0.019,0.039),0.009,bronze)
	_rod(switch+Vector3(0,-0.016,0.036),switch+Vector3(0,-0.031,0.056),0.013,iron,0.016)
	# Потускневшая шкала под стеклом и винты на крышке.
	var dial := fuse+Vector3(0,0.052,0.106)
	# Эмблема измерительного прибора, нанесённая на шкалу.
	var v_mark := dial+Vector3(0,0.014,0)
	for side in [-1,1]:
		_rod(v_mark,v_mark+Vector3(0.005*side,0.011,0),0.001,iron)
	for i in 17:
		var a := lerpf(-1.13,1.13,i/16.0)
		var dir := Vector3(sin(a),cos(a),0)
		_rod(dial+dir*0.067,dial+dir*(0.055 if i%4==0 else 0.062),0.001,iron)
	_rod(dial,dial+Vector3(-0.047,0.033,0.001),0.0021,dark)
	_ball(dial,Vector3.ONE*0.005,bronze)
	for x in [-0.155,0.155]:
		for y in [-0.221,0.221]:
			_screw(fuse+Vector3(x,y,0.082),0.008)
	for i in 5:
		var vent := fuse+Vector3(0,-0.123-i*0.02,0.082)
		_box(vent,Vector3(0.222,0.008,0.014),iron)
		_box(vent+Vector3(0,0.005,0.006),Vector3(0.227,0.006,0.018),green)
	_rod(fuse+Vector3(0.135,0,0.09),fuse+Vector3(0.135,0,0.117),0.019,bronze)
	for k in [1.02,1.115]:
		for y in [1.919,2.192,2.68]:
			_rod(Vector3(k,y-0.016,0.028),Vector3(k,y+0.016,0.028),0.016,bronze)
			_box(Vector3(k,y,0.012),Vector3(0.048,0.021,0.025),iron)
		_rod(Vector3(k,1.845,0.028),Vector3(k,2.77,0.028),0.011,iron)


func _pendant() -> void:
	_rod(Vector3(0,2.735,3),Vector3(0,2.804,3),0.061,dark,0.103)
	_rod(Vector3(0,2.54,3),Vector3(0,2.64,3),0.07,bronze,0.032)
	_rod(Vector3(0,2.626,3),Vector3(0,2.738,3),0.01,iron)
	for i in 4:
		var stem := Vector3(0,2.59+i*0.013,3)
		_rod(stem,stem+Vector3.UP*0.007,0.056-0.004*i,iron)
	shade = StandardMaterial3D.new()
	shade.cull_mode = BaseMaterial3D.CULL_DISABLED
	shade.albedo_color = Color("d9c3a0")
	shade.albedo_texture = preload("res://textures/linen_diff.jpg")
	shade.roughness = 0.92
	shade.emission_enabled = true
	shade.emission = Color("ffba62")
	shade.emission_texture = shade.albedo_texture
	shade.uv1_scale = Vector3(3,1,1)
	# Плиссированный абажур с нижним фигурным кантом.
	cloth = SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	cloth.set_material(shade)
	sewn = 0
	_patch(128,10,func(u,v): return _shade_point(TAU*u,v),1.0)
	cloth.generate_normals()
	var fabric := MeshInstance3D.new()
	fabric.mesh = cloth.commit()
	fabric.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fabric)
	cloth = null
	for i in 64:
		var a := TAU*i/64
		var b := a+TAU/64
		_rod(_shade_point(a,1),_shade_point(b,1),0.005,bronze)
		if i%8 == 0:
			for j in 6:
				_rod(_shade_point(a,j/6.0),_shade_point(a,(j+1)/6.0),0.0025,bronze)


func _shade_point(a: float,t: float) -> Vector3:
	var radius := 0.08+0.165*t-0.025*sin(PI*t)+0.006*cos(a*32.0)*sin(PI*t)
	return Vector3(radius*sin(a),2.581-0.184*t+0.009*cos(a*8.0)*t*t,3.0+radius*cos(a))


var shade: StandardMaterial3D
