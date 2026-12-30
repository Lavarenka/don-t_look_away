extends Node3D
## Столярка и латунь собираются один раз. На каждый материал одна поверхность.
const WOOD := preload("res://textures/servant_wood_basecolor.jpg")
const GRAIN := preload("res://textures/pbr/rusty_metal_03_arm_2k.jpg")
# Обои на |X| = 1.9225, начало координат мебели на |X| = 1.81.
# Середина задника толщиной 35 мм, в локальных координатах обеих стен.
const PHOTO_DEPTH := 1.81 - 1.9225 + 0.0175
const PHOTO_TARGET := Vector3(1.81 - PHOTO_DEPTH - 0.019,1.64,2.96)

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
	_frame(Vector3(0,1.47,PHOTO_DEPTH),0.41,0.53,preload("res://textures/portrait_stepan.png"))
	_frame(Vector3(0.48,1.68,PHOTO_DEPTH),0.23,0.29,preload("res://textures/portrait_vera.png"))
	_frame(Vector3(0.48,1.25,PHOTO_DEPTH),0.18,0.24,preload("res://textures/portrait_anya.png"))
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
	_frame(Vector3(1.17,1.64,PHOTO_DEPTH),0.34,0.47,preload("res://textures/photo_vera_small.png"))
	_frame(Vector3(2.55,1.84,PHOTO_DEPTH),0.48,0.34,preload("res://textures/attic_photo.png"))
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


var chain_mesh: MeshInstance3D
var door_mount: Node3D
var last_mount := Transform3D.IDENTITY


func _process(_delta: float) -> void:
	if not is_instance_valid(door_mount) or door_mount.global_transform.is_equal_approx(last_mount):
		return
	last_mount = door_mount.global_transform
	var pin := Vector3(0.226,1.357,0.032)
	chain_mesh.set_instance_shader_parameter("pin_offset",chain_mesh.to_local(door_mount.to_global(pin))-pin)


func _detail(scene: PackedScene) -> Node3D:
	var node := scene.instantiate() as Node3D
	add_child(node)
	node.transform = basis_frame
	var finishes := ["Oak","Tweed","Brass","Hide","Enamel","China","Link"]
	for part in node.find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count():
			var key: String = part.mesh.surface_get_material(i).resource_name
			if key == "Link":
				chain_mesh = part
			if key == "Print":
				var plate := StandardMaterial3D.new()
				plate.albedo_texture = preload("res://models/foyer/plates.png")
				plate.albedo_color = Color("97856d")
				plate.roughness = 0.76
				plate.metallic_specular = 0.12
				plate.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				part.set_surface_override_material(i,plate)
				continue
			if not finishes.has(key):
				continue
			if not _mats.has(key):
				var mat := ShaderMaterial.new()
				mat.shader = preload("res://shaders/foyer_detail.gdshader")
				mat.set_shader_parameter("finish",finishes.find(key))
				mat.set_shader_parameter("grain",preload("res://textures/pbr/wooden_floor_02_diff_2k.jpg"))
				mat.set_shader_parameter("oxidation",GRAIN)
				mat.set_shader_parameter("fibre",preload("res://textures/linen_nor.jpg"))
				_mats[key] = mat
			part.set_surface_override_material(i,_mats[key])
	return node


# В исходной паре одна туфля стоит на другой. Расставляем каждую на подошву.
func _shoes(pos: Vector3,k: float,yaw: float) -> void:
	var pair := preload("res://models/attic/shoes/shoes.gltf").instantiate()
	var meshes := pair.find_children("*","MeshInstance3D",true,false)
	var i := 0
	for shoe in meshes:
		var side := 1.0 if i == 0 else -1.0
		var location := pos+Vector3(side*0.071,0.0694*k,i*0.017)
		var angle := PI+yaw+side*0.085
		var axes := Basis(Vector3.UP,angle)
		var mi := MeshInstance3D.new()
		mi.mesh = shoe.mesh
		mi.transform = basis_frame*Transform3D(axes.scaled(Vector3.ONE*0.195*k),location)
		add_child(mi)
		var mat := mi.get_active_material(0).duplicate() as StandardMaterial3D
		mat.roughness = 0.78
		mat.metallic_specular = 0.22
		mi.material_override = mat
		i+=1
	pair.free()


func _rack() -> void:
	_detail(preload("res://models/foyer/wardrobe.glb"))
	_solid(Vector3(0,0.87,0.212),Vector3(1.53,1.74,0.444))
	_shoes(Vector3(-0.402,0.0005,0.617),0.89,-0.21)
	_shoes(Vector3(0.28,0.134,0.275),0.8,0.125)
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
	_detail(preload("res://models/foyer/fittings.glb"))
	door_mount = _detail(preload("res://models/foyer/door_mounts.glb"))
	var door: Node3D = get_parent().level.get_node("FrontDoorWall/small_door")
	door_mount.reparent(door,true)
	last_mount = door_mount.global_transform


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
	var cloth := SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	cloth.set_material(shade)
	for j in 11:
		for i in 129:
			cloth.set_uv(Vector2(i/128.0,j/10.0))
			cloth.add_vertex(_shade_point(TAU*i/128.0,j/10.0))
			if i and j:
				var k := j*129+i
				for idx in [k-130,k-129,k,k-130,k,k-1]:
					cloth.add_index(idx)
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
